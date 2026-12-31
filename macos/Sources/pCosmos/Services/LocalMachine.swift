import Darwin
import Foundation

enum Shell {
    /// Runs a system tool and returns what it printed. Anything it reports as an error is dropped.
    static func run(_ executable: String, _ arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        // Fixed number formats, but readable names in any script.
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LC_CTYPE": "UTF-8", "LC_NUMERIC": "C", "LC_TIME": "C"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

/// Facts the kernel gives about every process, also those of other users.
enum Kernel {
    struct Entry {
        let pid: Int32
        let ppid: Int32
        let startTime: UInt64
    }

    private static func entries(_ selector: [Int32]) -> [Entry] {
        var mib = [CTL_KERN, KERN_PROC] + selector
        var size = 0
        guard sysctl(&mib, u_int(mib.count), nil, &size, nil, 0) == 0, size > 0 else { return [] }
        let stride = MemoryLayout<kinfo_proc>.stride
        // Some room for processes that start between the two calls.
        var list = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 32)
        size = list.count * stride
        guard sysctl(&mib, u_int(mib.count), &list, &size, nil, 0) == 0 else { return [] }
        return list.prefix(size / stride).map {
            Entry(pid: $0.kp_proc.p_pid, ppid: $0.kp_eproc.e_ppid, startTime: UInt64(max(0, $0.kp_proc.p_un.__p_starttime.tv_sec)))
        }
    }

    static func allProcesses() -> [Entry] { entries([KERN_PROC_ALL]) }

    static func process(_ pid: Int32) -> Entry? { entries([KERN_PROC_PID, pid]).first { $0.pid == pid } }

    /// Idle time of all cores together, in 100 ns units.
    static func idleTime() -> UInt64 {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        // The kernel counts in hundredths of a second.
        return result == KERN_SUCCESS ? UInt64(info.cpu_ticks.2) * 100_000 : 0
    }

    /// App memory, wired and compressed, which is what Activity Monitor calls "Memory Used".
    static func usedMemory() -> UInt64 {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let internalPages = UInt64(info.internal_page_count), purgeable = UInt64(info.purgeable_count)
        let pages = (internalPages > purgeable ? internalPages - purgeable : 0) + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return pages * UInt64(getpagesize())
    }

    static func uptime() -> UInt64 {
        var boot = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 else { return 0 }
        return UInt64(max(0, Int(Date().timeIntervalSince1970) - boot.tv_sec))
    }
}

/// Reads the processes of this Mac with ps, lsof and the kernel.
public final class LocalMachine: Machine {
    public static let shared = LocalMachine()

    public let history = ProcessHistoryTracker()
    private let queue = DispatchQueue(label: "pcosmos.local", qos: .userInitiated)
    private let builder = ProcessListBuilder(isMac: true)
    private var meter = CpuMeter()
    private var folders: [String: String] = [:]

    public init() {}

    public func scan(_ options: ScanOptions) async throws -> ScanResult {
        try await queue.perform { self.scanNow(options) }
    }

    /// For the command line.
    public func scanSync(_ options: ScanOptions) -> ScanResult {
        queue.sync { scanNow(options) }
    }

    private func scanNow(_ options: ScanOptions) -> ScanResult {
        let cores = ProcessInfo.processInfo.activeProcessorCount
        if !meter.isPrimed {
            var first = readProcesses(withCommands: false)
            _ = meter.measure(ticks: Self.clock(), idle: Kernel.idleTime(), cores: cores, processes: &first)
            Thread.sleep(forTimeInterval: 0.5)
        }
        var processes = readProcesses(withCommands: true)
        let cpu = meter.measure(ticks: Self.clock(), idle: Kernel.idleTime(), cores: cores, processes: &processes)
        let sockets = Self.parseSockets(Shell.run("/usr/sbin/lsof", ["-nP", "-i", "-F", "pPnT"]), includeUDP: options.includeUDP)
        addFolders(to: &processes, sockets: sockets)

        let version = ProcessInfo.processInfo.operatingSystemVersion
        let host = HostInfo(
            hostname: Self.computerName(),
            os: "macOS \(version.majorVersion).\(version.minorVersion)",
            cores: cores,
            cpu: cpu,
            totalMemory: ProcessInfo.processInfo.physicalMemory,
            usedMemory: Kernel.usedMemory(),
            uptimeSeconds: Kernel.uptime()
        )
        return ScanResult(host: host, processes: builder.build(processes, sockets: sockets, history: history, options: options))
    }

    static func clock() -> UInt64 { DispatchTime.now().uptimeNanoseconds / 100 }

    static func computerName() -> String {
        // Not ProcessInfo.hostName, which can wait for a DNS server.
        var buffer = [CChar](repeating: 0, count: 256)
        guard gethostname(&buffer, buffer.count - 1) == 0 else { return "This Mac" }
        let name = String(cString: buffer)
        return name.hasSuffix(".local") ? String(name.dropLast(6)) : name
    }

    // MARK: - Processes

    private func readProcesses(withCommands: Bool) -> [RawProcess] {
        // Read before ps starts, so the tools used here don't show up themselves.
        let kernel = Dictionary(Kernel.allProcesses().map { ($0.pid, $0) }, uniquingKeysWith: { a, _ in a })
        var commands: [Int32: String] = [:]
        if withCommands {
            for line in Shell.run("/bin/ps", ["-axww", "-o", "pid=,command="]).split(separator: "\n") {
                if let (fields, rest) = Self.split(line, fields: 1), let pid = Int32(fields[0]) { commands[pid] = rest }
            }
        }
        return Shell.run("/bin/ps", ["-axww", "-o", "pid=,rss=,time=,user=,comm="]).split(separator: "\n").compactMap { line in
            guard let (fields, path) = Self.split(line, fields: 4), let pid = Int32(fields[0]), let entry = kernel[pid] else { return nil }
            let isPath = path.hasPrefix("/")
            var p = RawProcess(pid: pid, name: isPath ? (path as NSString).lastPathComponent : path)
            p.ppid = entry.ppid
            p.startTime = entry.startTime
            p.memory = (UInt64(fields[1]) ?? 0) * 1024
            p.cpuTime = Self.parseTime(fields[2])
            p.user = String(fields[3])
            p.executable = isPath ? path : ""
            p.command = commands[pid] ?? ""
            return p
        }
    }

    /// Splits off the first columns. The rest of the line stays as it is, spaces included.
    static func split(_ line: Substring, fields: Int) -> ([Substring], String)? {
        var rest = line.drop { $0 == " " }
        var out: [Substring] = []
        for _ in 0..<fields {
            guard let end = rest.firstIndex(of: " ") else { return nil }
            out.append(rest[..<end])
            rest = rest[end...].drop { $0 == " " }
        }
        return (out, String(rest))
    }

    /// CPU time as ps prints it, "12:34.56" or "1:02:03.45", in 100 ns units.
    static func parseTime(_ text: Substring) -> UInt64 {
        let seconds = text.split(separator: ":").reduce(0.0) { $0 * 60 + (Double($1) ?? 0) }
        return UInt64((seconds * 10_000_000).rounded())
    }

    // MARK: - Sockets and folders

    static func parseSockets(_ output: String, includeUDP: Bool = false) -> [SocketEntry] {
        var out: [SocketEntry] = []
        var pid: Int32 = 0
        var transport = "", name = "", listening = false
        func finish() {
            defer { (transport, name, listening) = ("", "", false) }
            guard pid > 0, !name.isEmpty else { return }
            let isPeer = name.contains("->")
            let local = isPeer ? String(name[..<name.range(of: "->")!.lowerBound]) : name
            guard let colon = local.lastIndex(of: ":") else { return }
            let port = Int(local[local.index(after: colon)...]) ?? 0
            let accepts = port > 0 && (listening || (includeUDP && transport == "UDP" && !isPeer))
            out.append(SocketEntry(pid: pid, port: port, address: String(local[..<colon]), transport: transport, listening: accepts))
        }
        for line in output.split(separator: "\n") {
            let value = line.dropFirst()
            switch line.first {
            case "p": finish(); pid = Int32(value) ?? 0
            case "f": finish()
            case "P": transport = String(value)
            case "n": name = String(value)
            case "T": if value == "ST=LISTEN" { listening = true }
            default: break
            }
        }
        finish()
        return out
    }

    /// Working folders come from lsof, which is slow, so each process is asked once.
    private func addFolders(to processes: inout [RawProcess], sockets: [SocketEntry]) {
        let me = NSUserName()
        let listening = Set(sockets.filter(\.listening).map(\.pid))
        let wanted = processes.filter { p in
            p.user == me && (listening.contains(p.pid) || ["node", "bun", "deno", "ruby", "java", "php", "python"].contains { p.name.lowercased().hasPrefix($0) })
        }
        let key = { (p: RawProcess) in "\(p.pid):\(p.startTime)" }
        folders = folders.filter { entry in wanted.contains { key($0) == entry.key } }
        let missing = wanted.filter { folders[key($0)] == nil }
        if !missing.isEmpty {
            let found = Self.workingDirectories(missing.map(\.pid))
            for p in missing { folders[key(p)] = found[p.pid] ?? "" }
        }
        for i in processes.indices { processes[i].workingDirectory = folders[key(processes[i])] ?? "" }
    }

    static func workingDirectories(_ pids: [Int32]) -> [Int32: String] {
        let list = pids.map(String.init).joined(separator: ",")
        var out: [Int32: String] = [:]
        var pid: Int32 = 0
        for line in Shell.run("/usr/sbin/lsof", ["-a", "-d", "cwd", "-Fn", "-p", list]).split(separator: "\n") {
            if line.first == "p" { pid = Int32(line.dropFirst()) ?? 0 }
            if line.first == "n" { out[pid] = String(line.dropFirst()) }
        }
        return out
    }

    // MARK: - Stopping

    public func kill(pid: Int32, startTime: UInt64, mode: KillMode) async throws {
        try await queue.perform { try Self.killNow(pid: pid, startTime: startTime, mode: mode) }
    }

    static func killNow(pid: Int32, startTime: UInt64, mode: KillMode) throws {
        guard pid > 1 else { throw MachineError(.request, "macOS can't run without this process.") }
        guard let entry = Kernel.process(pid) else { throw MachineError(.request, "PID \(pid) has already exited.") }
        if startTime > 0, entry.startTime != startTime {
            throw MachineError(.request, "PID \(pid) now belongs to a different process, so it was left alone.")
        }
        // Collected first: once the parent is gone, its children can't be found any more.
        let children = mode == .tree ? descendants(of: pid, in: Kernel.allProcesses()) : []
        guard Darwin.kill(pid, mode == .graceful ? SIGTERM : SIGKILL) == 0 else {
            throw MachineError(.request, errno == EPERM
                ? "macOS does not allow you to stop PID \(pid), because it belongs to the system or another user."
                : "PID \(pid) could not be stopped: \(String(cString: strerror(errno)))")
        }
        for child in children { Darwin.kill(child, SIGKILL) }
    }

    static func descendants(of root: Int32, in all: [Kernel.Entry]) -> [Int32] {
        let children = Dictionary(grouping: all, by: \.ppid)
        var out: [Int32] = []
        var next = [root]
        while let pid = next.popLast() {
            for child in children[pid] ?? [] where child.pid > 1 && child.pid != root && !out.contains(child.pid) {
                out.append(child.pid)
                next.append(child.pid)
            }
        }
        return out
    }
}
