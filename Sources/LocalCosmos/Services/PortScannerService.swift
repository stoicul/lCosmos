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

        // 2. Batch fetch process details with ps
        let uniquePids = Array(Set(rawEntries.map { $0.pid }))
        let metadataMap = fetchProcessMetadata(pids: uniquePids)

        // 3. Assemble ProcessPortInfo list
        var results: [ProcessPortInfo] = []
        var seenIds = Set<String>()

        for entry in rawEntries {
            let meta = metadataMap[entry.pid]
            let cmdLine = meta?.command ?? entry.processName
            let fullUser = meta?.user.isEmpty == false ? meta!.user : entry.user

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
        return (address.isEmpty ? "*" : address, port)
    }

    private func fetchProcessMetadata(pids: [Int32]) -> [Int32: ProcessMetadata] {
        guard !pids.isEmpty else { return [:] }
        var result: [Int32: ProcessMetadata] = [:]

        // Batch in chunks of 50 pids to avoid ARG_MAX
        let chunkSize = 50
        for i in stride(from: 0, to: pids.count, by: chunkSize) {
            let chunk = Array(pids[i..<min(i + chunkSize, pids.count)])
            let pidArgs = chunk.map { "\($0)" }.joined(separator: ",")
            let output = runCommand(executable: "/bin/ps", arguments: ["-o", "pid=,%cpu=,rss=,user=,command=", "-p", pidArgs])

            let lines = output.split(whereSeparator: \.isNewline)
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                let tokens = trimmed.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true)
                guard tokens.count >= 5,
                      let pid = Int32(tokens[0]),
                      let cpu = Double(tokens[1]),
                      let rssKb = UInt64(tokens[2]) else { continue }

                let user = String(tokens[3])
                let cmd = String(tokens[4])
                let memoryBytes = rssKb * 1024

                result[pid] = ProcessMetadata(
                    pid: pid,
                    cpu: cpu,
                    memoryBytes: memoryBytes,
                    command: cmd,
                    user: user
                )
            }
        }

        return result
    }

    private func extractExecutablePath(from commandLine: String) -> String {
        let trimmed = commandLine.trimmingCharacters(in: .whitespaces)
        guard let firstSpace = trimmed.firstIndex(of: " ") else {
            return trimmed
        }
        return String(trimmed[..<firstSpace])
    }

    private func runCommand(executable: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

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
