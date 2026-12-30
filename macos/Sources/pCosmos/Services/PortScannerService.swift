import Foundation

public struct ProcessMetadata {
    public let pid: Int32
    public let cpu: Double
    public let memoryBytes: UInt64
    public let command: String
    public let user: String
}

public final class PortScannerService {
    public static let shared = PortScannerService()

    private init() {}

    /// Async scan for UI
    public func scanListeningPorts(includeUDP: Bool = false) async -> [ProcessPortInfo] {
        return await Task.detached(priority: .userInitiated) {
            self.performScan(includeUDP: includeUDP)
        }.value
    }

    /// Synchronous scan for CLI
    public func scanListeningPortsSync(includeUDP: Bool = false) -> [ProcessPortInfo] {
        return performScan(includeUDP: includeUDP)
    }

    private func performScan(includeUDP: Bool) -> [ProcessPortInfo] {
        var rawEntries: [(pid: Int32, processName: String, user: String, address: String, port: Int, proto: String)] = []

        // 1. Run lsof for TCP listening ports
        let tcpOutput = runCommand(executable: "/usr/sbin/lsof", arguments: ["-iTCP", "-sTCP:LISTEN", "-P", "-n", "-F", "pcnTu"])
        parseLsofOutput(tcpOutput, protocolName: "TCP", into: &rawEntries)

        if includeUDP {
            let udpOutput = runCommand(executable: "/usr/sbin/lsof", arguments: ["-iUDP", "-P", "-n", "-F", "pcnTu"])
            parseLsofOutput(udpOutput, protocolName: "UDP", into: &rawEntries)
        }

        guard !rawEntries.isEmpty else { return [] }

        // 2. Batch fetch process details with ps and cwd with lsof
        let uniquePids = Array(Set(rawEntries.map { $0.pid }))
        let metadataMap = fetchProcessMetadata(pids: uniquePids)
        let cwdMap = fetchWorkingDirectoryMap(pids: uniquePids)

        // 3. Assemble ProcessPortInfo list
        var results: [ProcessPortInfo] = []
        var seenIds = Set<String>()

        for entry in rawEntries {
            let meta = metadataMap[entry.pid]
            let cmdLine = meta?.command ?? entry.processName
            let fullUser = meta?.user.isEmpty == false ? meta!.user : entry.user
            let cwd = cwdMap[entry.pid] ?? ""

            let match = KnownPortsRegistry.matchService(
                port: entry.port,
                processName: entry.processName,
                commandLine: cmdLine
            )

            let isIPv6 = entry.address.contains(":") || entry.address.contains("[")
            let ipVersion = isIPv6 ? "IPv6" : "IPv4"

            let portInfo = ProcessPortInfo(
                port: entry.port,
                pid: entry.pid,
                processName: entry.processName,
                executablePath: extractExecutablePath(from: cmdLine),
                commandLine: cmdLine,
                workingDirectory: cwd,
                user: fullUser,
                transportProtocol: entry.proto,
                ipVersion: ipVersion,
                localAddress: entry.address,
                state: "LISTEN",
                serviceName: match.name,
                category: match.category,
                serviceDescription: match.description,
                cpuPercentage: meta?.cpu ?? 0.0,
                memoryBytes: meta?.memoryBytes ?? 0,
                isFavorite: false,
                isHidden: false,
                detectedAt: Date()
            )

            if !seenIds.contains(portInfo.id) {
                seenIds.insert(portInfo.id)
                results.append(portInfo)
            }
        }

        // Sort by Category, then Port
        return results.sorted { a, b in
            if a.category != b.category {
                return a.category.rawValue < b.category.rawValue
            }
            return a.port < b.port
        }
    }

    private func parseLsofOutput(_ output: String, protocolName: String, into entries: inout [(pid: Int32, processName: String, user: String, address: String, port: Int, proto: String)]) {
        var currentPid: Int32 = 0
        var currentName: String = ""
        var currentUser: String = ""

        let lines = output.split(whereSeparator: \.isNewline)
        for line in lines {
            guard let firstChar = line.first else { continue }
            let value = String(line.dropFirst())

            switch firstChar {
            case "p":
                currentPid = Int32(value) ?? 0
            case "c":
                currentName = value
            case "u":
                currentUser = value
            case "n":
                if let parsed = parseAddressAndPort(value) {
                    entries.append((
                        pid: currentPid,
                        processName: currentName,
                        user: currentUser,
                        address: parsed.address,
                        port: parsed.port,
                        proto: protocolName
                    ))
                }
            default:
                break
            }
        }
    }

    private func parseAddressAndPort(_ raw: String) -> (address: String, port: Int)? {
        // e.g. "*:3000", "127.0.0.1:8000", "[::1]:5173", "*:*"
        guard let lastColonIndex = raw.lastIndex(of: ":") else { return nil }
        let portStr = String(raw[raw.index(after: lastColonIndex)...])
        guard let port = Int(portStr), port > 0 else { return nil }

        let address = String(raw[..<lastColonIndex])
        return (address: address.isEmpty ? "*" : address, port: port)
    }

    private func fetchProcessMetadata(pids: [Int32]) -> [Int32: ProcessMetadata] {
        guard !pids.isEmpty else { return [:] }
        let pidArg = pids.map { "\($0)" }.joined(separator: ",")
        let output = runCommand(executable: "/bin/ps", arguments: ["-p", pidArg, "-o", "pid=,%cpu=,rss=,user=,command="])

        var map: [Int32: ProcessMetadata] = [:]
        let lines = output.split(whereSeparator: \.isNewline)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            // Format: PID %CPU RSS USER COMMAND...
            let tokens = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard tokens.count >= 5 else { continue }

            guard let pid = Int32(tokens[0]),
                  let cpu = Double(tokens[1]),
                  let rssKb = UInt64(tokens[2]) else { continue }

            let user = tokens[3]
            let command = tokens[4...].joined(separator: " ")
            let memoryBytes = rssKb * 1024

            map[pid] = ProcessMetadata(
                pid: pid,
                cpu: cpu,
                memoryBytes: memoryBytes,
                command: command,
                user: user
            )
        }

        return map
    }

    private func fetchWorkingDirectoryMap(pids: [Int32]) -> [Int32: String] {
        guard !pids.isEmpty else { return [:] }
        let pidArg = pids.map { "\($0)" }.joined(separator: ",")
        let output = runCommand(executable: "/usr/sbin/lsof", arguments: ["-a", "-d", "cwd", "-Fn", "-p", pidArg])

        var map: [Int32: String] = [:]
        var currentPid: Int32 = 0

        let lines = output.split(whereSeparator: \.isNewline)
        for line in lines {
            guard let first = line.first else { continue }
            let val = String(line.dropFirst())
            if first == "p" {
                currentPid = Int32(val) ?? 0
            } else if first == "n" && currentPid > 0 {
                map[currentPid] = val
            }
        }
        return map
    }

    private func extractExecutablePath(from command: String) -> String {
        let firstToken = command.components(separatedBy: " ").first ?? ""
        if firstToken.hasPrefix("/") {
            return firstToken
        }
        return ""
    }

    private func runCommand(executable: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe() // Silence stderr

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
