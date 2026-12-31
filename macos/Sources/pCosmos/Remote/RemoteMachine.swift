import Darwin
import Foundation

/// A Windows server reached over SSH.
///
/// One ssh process stays open and runs PowerShell on the server. Requests go in as lines and replies come back
/// as lines of JSON, so nothing is installed on the server and no extra port is opened there.
public final class RemoteMachine: Machine {
    static let mark = Data("@@PCOSMOS@@".utf8)

    private struct Tunnel {
        let localPort: Int
        let ssh: SSHProcess
    }

    /// Replies wait here between the reading thread and the request that needs them.
    private final class Inbox {
        private let condition = NSCondition()
        private var replies: [[String: Any]] = []
        private var closed = false

        func add(_ line: Data?) {
            condition.lock()
            defer { condition.unlock() }
            if let line {
                // Lines without the mark are login banners and the like.
                guard let mark = line.range(of: RemoteMachine.mark),
                      let reply = try? JSONSerialization.jsonObject(with: line[mark.upperBound...]) as? [String: Any] else { return }
                replies.append(reply)
            } else {
                closed = true
            }
            condition.broadcast()
        }

        enum Outcome { case reply([String: Any]), closed, timeout }

        func wait(id: Int, until deadline: Date) -> Outcome {
            condition.lock()
            defer { condition.unlock() }
            while true {
                if let i = replies.firstIndex(where: { ($0["id"] as? NSNumber)?.intValue == id }) {
                    let reply = replies[i]
                    // Anything older belongs to a request that timed out.
                    replies.removeFirst(i + 1)
                    return .reply(reply)
                }
                if closed { return .closed }
                if !condition.wait(until: deadline) { return .timeout }
            }
        }
    }

    public let profile: HostProfile
    public let history = ProcessHistoryTracker()
    public private(set) var host = HostInfo()

    private let secret: String?
    private let queue: DispatchQueue
    private let ssh: SSHProcess
    private let inbox: Inbox
    private let builder = ProcessListBuilder(isMac: false)
    private var meter = CpuMeter()
    private var boot: UInt64 = 0
    private var nextId = 0
    private var tunnels: [Int: Tunnel] = [:]

    /// Connects and says hello. Blocks, so call it through `connect`.
    private init(profile: HostProfile, secret: String?) throws {
        try profile.validate()
        self.profile = profile
        self.secret = secret
        queue = DispatchQueue(label: "pcosmos.remote.\(profile.id)", qos: .userInitiated)
        let askpass = try secret.map(Askpass.init)
        let inbox = Inbox()
        self.inbox = inbox
        let arguments = SSH.arguments(for: profile, hasSecret: secret != nil, command: "powershell.exe -NoProfile -NonInteractive -Command -")
        ssh = try SSHProcess(SSH.process(arguments, askpass: askpass), onLine: inbox.add)
        // If this fails ssh has already ended, and the first request reports why.
        try? ssh.write(AgentScript.source)

        let hello = try request(["op": "hello"], timeout: 45)
        host.hostname = hello["hostname"] as? String ?? profile.host
        host.os = hello["os"] as? String ?? "Windows"
        host.cores = max(1, (hello["cores"] as? NSNumber)?.intValue ?? 1)
        host.elevated = hello["elevated"] as? Bool
        boot = (hello["boot"] as? NSNumber)?.uint64Value ?? 0
        withExtendedLifetime(askpass) {}
    }

    public static func connect(_ profile: HostProfile, secret: String?) async throws -> RemoteMachine {
        try await DispatchQueue.global(qos: .userInitiated).perform { try RemoteMachine(profile: profile, secret: secret) }
    }

    /// Closes the connection and its tunnels right away, also in the middle of a request.
    public func close() {
        ssh.stop()
        queue.async { self.tunnels = [:] }
    }

    // MARK: - Requests

    private func closedError() -> MachineError {
        // Give the last words on stderr a moment to arrive.
        Thread.sleep(forTimeInterval: 0.25)
        return SSH.explain(profile, ssh.errors)
    }

    private func request(_ body: [String: Any], timeout: TimeInterval) throws -> [String: Any] {
        nextId += 1
        var body = body
        body["id"] = nextId
        // Requests hold only numbers and fixed words, so there is nothing to escape inside the quotes.
        let json = String(decoding: try JSONSerialization.data(withJSONObject: body, options: .sortedKeys), as: UTF8.self)
        do {
            try ssh.write("Invoke-PCosmos '\(json)'\n")
        } catch {
            throw closedError()
        }
        switch inbox.wait(id: nextId, until: Date().addingTimeInterval(timeout)) {
        case .reply(let reply):
            if let error = reply["error"] as? String { throw MachineError(.request, error) }
            return reply["data"] as? [String: Any] ?? [:]
        case .closed:
            throw closedError()
        case .timeout:
            throw MachineError(.timeout, "\(profile.host) did not answer within \(Int(timeout)) seconds.")
        }
    }

    // MARK: - Machine

    public func scan(_ options: ScanOptions) async throws -> ScanResult {
        try await queue.perform { try self.scanNow(options) }
    }

    private func readProcesses() throws -> (data: [String: Any], processes: [RawProcess]) {
        let data = try request(["op": "scan"], timeout: 30)
        var processes = Self.parseProcesses(data)
        let number = { (key: String) in (data[key] as? NSNumber)?.uint64Value ?? 0 }
        host.cpu = meter.measure(ticks: number("ticks"), idle: number("idle"), cores: host.cores, processes: &processes)
        return (data, processes)
    }

    private func scanNow(_ options: ScanOptions) throws -> ScanResult {
        if !meter.isPrimed {
            _ = try readProcesses()
            Thread.sleep(forTimeInterval: 0.3)
        }
        let (data, processes) = try readProcesses()
        let number = { (key: String) in (data[key] as? NSNumber)?.uint64Value ?? 0 }
        let (total, free) = (number("total_kb") * 1024, number("free_kb") * 1024)
        host.totalMemory = total
        host.usedMemory = total > free ? total - free : 0
        // .NET ticks count from year 1; 62135596800 is the Unix epoch in those seconds.
        let now = number("ticks") / 10_000_000
        host.uptimeSeconds = now > 62_135_596_800 + boot ? now - 62_135_596_800 - boot : 0

        let sockets = Self.parseNetstat(data["netstat"] as? String ?? "")
        return ScanResult(host: host, processes: builder.build(processes, sockets: sockets, history: history, options: options))
    }

    static func parseProcesses(_ data: [String: Any]) -> [RawProcess] {
        (data["procs"] as? [[Any]] ?? []).compactMap { row in
            guard row.count >= 8 else { return nil }
            let number = { (i: Int) in (row[i] as? NSNumber)?.uint64Value ?? 0 }
            let text = { (i: Int) in row[i] as? String ?? "" }
            var p = RawProcess(pid: Int32(truncatingIfNeeded: number(0)), name: text(2))
            p.ppid = Int32(truncatingIfNeeded: number(1))
            p.command = text(3)
            p.executable = text(4)
            p.cpuTime = number(5)
            p.memory = number(6)
            p.startTime = number(7)
            return p
        }
    }

    static func parseNetstat(_ text: String) -> [SocketEntry] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let parts = line.split(whereSeparator: \.isWhitespace)
            guard parts.count >= 4, let pid = parts.last.flatMap({ Int32($0) }), pid > 0 else { return nil }
            let transport = parts[0].uppercased()
            guard ["TCP", "UDP"].contains(transport), let colon = parts[1].lastIndex(of: ":"),
                  let port = Int(parts[1][parts[1].index(after: colon)...]) else { return nil }
            // A listening socket has no peer, so its remote port is 0. The state column
            // can't be used because Windows translates it ("LISTENING", "ABHÖREN", ...).
            return SocketEntry(pid: pid, port: port, address: String(parts[1][..<colon]), transport: transport,
                               listening: transport == "TCP" && parts[2].hasSuffix(":0"))
        }
    }

    public func kill(pid: Int32, startTime: UInt64, mode: KillMode) async throws {
        try await queue.perform {
            let reply = try self.request(["op": "kill", "pid": Int(pid), "start": startTime, "mode": mode.rawValue], timeout: 30)
            if (reply["code"] as? NSNumber)?.intValue == 0 { return }
            let text = reply["text"] as? String ?? ""
            throw MachineError(.request, text.isEmpty ? "The process could not be stopped." : text)
        }
    }

    // MARK: - Tunnels

    /// Makes a port of the server available on this Mac and returns the local port.
    public func openTunnel(to port: Int) async throws -> Int {
        try await queue.perform { try self.openTunnelNow(port) }
    }

    private func openTunnelNow(_ port: Int) throws -> Int {
        if let tunnel = tunnels[port], tunnel.ssh.process.isRunning { return tunnel.localPort }
        tunnels[port] = nil
        // The same number keeps links and sign-in redirects working. Take any free one if it is in use here.
        guard let localPort = (LocalPort.accepts(port) ? nil : LocalPort.free(port)) ?? LocalPort.free(0) else {
            throw MachineError(.request, "No free port on this Mac.")
        }
        let askpass = try secret.map(Askpass.init)
        // findstr waits on its input, so the tunnel closes with this app even if the app crashes.
        var arguments = SSH.arguments(for: profile, hasSecret: secret != nil, options: ["ExitOnForwardFailure=yes"], command: "findstr.exe pcosmos-tunnel")
        arguments.insert(contentsOf: ["-L", "127.0.0.1:\(localPort):localhost:\(port)"], at: 0)
        let tunnel = Tunnel(localPort: localPort, ssh: try SSHProcess(SSH.process(arguments, askpass: askpass), onLine: nil))
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if !tunnel.ssh.process.isRunning {
                Thread.sleep(forTimeInterval: 0.25)
                throw SSH.explain(profile, tunnel.ssh.errors)
            }
            if LocalPort.accepts(localPort) {
                tunnels[port] = tunnel
                return localPort
            }
            Thread.sleep(forTimeInterval: 0.15)
        }
        withExtendedLifetime(askpass) {}
        throw MachineError(.timeout, "The tunnel did not open in time.")
    }
}

/// Ports on this Mac's own loopback address.
enum LocalPort {
    private static func withSocket<T>(_ port: Int, _ body: (Int32, UnsafePointer<sockaddr>, socklen_t) -> T) -> T? {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = in_port_t(UInt16(clamping: port)).bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { body(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
    }

    static func accepts(_ port: Int) -> Bool {
        withSocket(port) { fd, address, size in Darwin.connect(fd, address, size) == 0 } ?? false
    }

    /// The port if it can be used, or any free one for 0.
    static func free(_ port: Int) -> Int? {
        withSocket(port) { fd, address, size -> Int? in
            guard Darwin.bind(fd, address, size) == 0 else { return nil }
            var bound = sockaddr_in()
            var length = socklen_t(MemoryLayout<sockaddr_in>.size)
            let result = withUnsafeMutablePointer(to: &bound) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
            }
            return result == 0 ? Int(UInt16(bigEndian: bound.sin_port)) : nil
        } ?? nil
    }
}
