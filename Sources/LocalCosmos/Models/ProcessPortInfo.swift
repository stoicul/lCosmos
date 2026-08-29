import Foundation

public struct ProcessPortInfo: Identifiable, Hashable, Codable {
    public var id: String {
        "\(pid):\(port):\(transportProtocol):\(localAddress)"
    }

    public let port: Int
    public let pid: Int32
    public let processName: String
    public let executablePath: String
    public let commandLine: String
    public let user: String
    public let transportProtocol: String // TCP or UDP
    public let ipVersion: String // IPv4 or IPv6
    public let localAddress: String // 127.0.0.1, 0.0.0.0, *, ::1
    public let state: String // LISTEN, IDLE, etc.
    public let serviceName: String
    public let category: ServiceCategory
    public let serviceDescription: String
    public var cpuPercentage: Double
    public var memoryBytes: UInt64
    public var isFavorite: Bool
    public var isHidden: Bool
    public let detectedAt: Date

    // Rolling Metrics over time window
    public var avgMemoryBytes: UInt64?
    public var avgCpuPercentage: Double?
    public var peakMemoryBytes: UInt64?
    public var peakCpuPercentage: Double?
    public var compositeScore: Double?
    public var sampleCount: Int?

    public init(
        port: Int,
        pid: Int32,
        processName: String,
        executablePath: String = "",
        commandLine: String = "",
        user: String = "",
        transportProtocol: String = "TCP",
        ipVersion: String = "IPv4",
        localAddress: String = "127.0.0.1",
        state: String = "LISTEN",
        serviceName: String = "",
        category: ServiceCategory = .other,
        serviceDescription: String = "",
        cpuPercentage: Double = 0.0,
        memoryBytes: UInt64 = 0,
        isFavorite: Bool = false,
        isHidden: Bool = false,
        detectedAt: Date = Date(),
        avgMemoryBytes: UInt64? = nil,
        avgCpuPercentage: Double? = nil,
        peakMemoryBytes: UInt64? = nil,
        peakCpuPercentage: Double? = nil,
        compositeScore: Double? = nil,
        sampleCount: Int? = nil
    ) {
        self.port = port
        self.pid = pid
        self.processName = processName
        self.executablePath = executablePath
        self.commandLine = commandLine
        self.user = user
        self.transportProtocol = transportProtocol
        self.ipVersion = ipVersion
        self.localAddress = localAddress
        self.state = state
        self.serviceName = serviceName.isEmpty ? processName : serviceName
        self.category = category
        self.serviceDescription = serviceDescription
        self.cpuPercentage = cpuPercentage
        self.memoryBytes = memoryBytes
        self.isFavorite = isFavorite
        self.isHidden = isHidden
        self.detectedAt = detectedAt
        self.avgMemoryBytes = avgMemoryBytes
        self.avgCpuPercentage = avgCpuPercentage
        self.peakMemoryBytes = peakMemoryBytes
        self.peakCpuPercentage = peakCpuPercentage
        self.compositeScore = compositeScore
        self.sampleCount = sampleCount
    }

    public var webURL: URL? {
        let host = (localAddress == "0.0.0.0" || localAddress == "*" || localAddress == "::1" || localAddress == "::") ? "localhost" : localAddress
        return URL(string: "http://\(host):\(port)")
    }

    public var formattedMemory: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(memoryBytes))
    }

    public var formattedAvgMemory: String {
        guard let avg = avgMemoryBytes else { return formattedMemory }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(avg))
    }

    public var formattedPeakMemory: String {
        guard let peak = peakMemoryBytes else { return formattedMemory }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(peak))
    }

    public var isSystemDaemon: Bool {
        category == .system || user == "root" || executablePath.hasPrefix("/System/") || executablePath.hasPrefix("/usr/libexec/")
    }

    /// Derives the high-level application or project folder name from binary / commandline paths
    public var derivedAppName: String {
        let fullTarget = executablePath.isEmpty ? commandLine : executablePath
        if let appRange = fullTarget.range(of: "[^/\\s]+\\.app", options: .regularExpression) {
            let appName = String(fullTarget[appRange])
            return appName.replacingOccurrences(of: ".app", with: "")
        }

        if !commandLine.isEmpty {
            let components = commandLine.components(separatedBy: " ")
            for comp in components {
                if comp.hasPrefix("/") && !comp.hasPrefix("/usr/") && !comp.hasPrefix("/System/") && !comp.hasPrefix("/bin/") && !comp.hasPrefix("/opt/homebrew/") {
                    let url = URL(fileURLWithPath: comp)
                    let folder = url.deletingLastPathComponent().lastPathComponent
                    if !folder.isEmpty && folder != "/" && folder != "Users" && folder != "bin" {
                        return "\(folder) (\(processName))"
                    }
                }
            }
        }

        return serviceName.isEmpty ? processName : serviceName
    }

    /// Rich tooltip information on hover
    public var tooltipText: String {
        var lines: [String] = []
        lines.append("📦 App: \(derivedAppName)")
        if !executablePath.isEmpty {
            lines.append("📍 Binary: \(executablePath)")
        }
        if !commandLine.isEmpty && commandLine != executablePath {
            let truncatedCmd = commandLine.count > 140 ? String(commandLine.prefix(140)) + "..." : commandLine
            lines.append("⚡️ Command: \(truncatedCmd)")
        }
        lines.append("🔢 PID: \(pid) • Port: \(port) (\(transportProtocol))")
        if memoryBytes > 0 {
            lines.append("📊 Memory: \(formattedMemory) • CPU: \(String(format: "%.1f%%", cpuPercentage))")
        }
        return lines.joined(separator: "\n")
    }
}
