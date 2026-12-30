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
    public let workingDirectory: String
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
        workingDirectory: String = "",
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
        self.workingDirectory = workingDirectory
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

    /// Derived clean project folder path (last 1-2-3 relevant folder levels)
    public var projectFolderName: String {
        let raw = !workingDirectory.isEmpty && workingDirectory != "/" ? workingDirectory : extractPathFromCommand(commandLine)
        guard !raw.isEmpty && raw != "/" && !raw.hasPrefix("/System") && !raw.hasPrefix("/usr") else { return "" }

        // Remove home prefix
        var path = raw
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            path = String(path.dropFirst(home.count))
        }
        path = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        let genericIgnore: Set<String> = ["users", "personal", "projects", "work", "developer", "repos", "workspace", "src", "poc"]
        let rawParts = path.components(separatedBy: "/").filter { !$0.isEmpty }

        let filtered = rawParts.filter { !genericIgnore.contains($0.lowercased()) }
        let candidates = filtered.isEmpty ? rawParts : filtered

        if candidates.isEmpty { return "" }
        let slice = candidates.suffix(min(3, candidates.count))
        return slice.joined(separator: "/")
    }

    /// High-level display title: uses the derived project folder name if available, otherwise app or service name
    public var displayTitle: String {
        let proj = projectFolderName
        if !proj.isEmpty {
            return proj
        }
        return derivedAppName
    }

    /// Subtitle badge / technology name (e.g. Next.js, Vite, Python, Node)
    public var technologyName: String {
        if !serviceName.isEmpty && serviceName != processName && serviceName != displayTitle {
            return serviceName
        }
        return processName
    }

    /// Derives the high-level application name from binary / commandline paths
    public var derivedAppName: String {
        let fullTarget = executablePath.isEmpty ? commandLine : executablePath
        if let appRange = fullTarget.range(of: "[^/\\s]+\\.app", options: .regularExpression) {
            let appName = String(fullTarget[appRange])
            return appName.replacingOccurrences(of: ".app", with: "")
        }

        if !projectFolderName.isEmpty {
            return projectFolderName
        }

        return serviceName.isEmpty ? processName : serviceName
    }

    /// Rich tooltip information on hover
    public var tooltipText: String {
        var lines: [String] = []
        if !projectFolderName.isEmpty {
            lines.append("📁 Project: \(projectFolderName)")
        }
        lines.append("📦 App: \(derivedAppName)")
        if !workingDirectory.isEmpty && workingDirectory != "/" {
            lines.append("📂 CWD: \(workingDirectory)")
        }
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

    private func extractPathFromCommand(_ cmd: String) -> String {
        let components = cmd.components(separatedBy: " ")
        for comp in components {
            if comp.hasPrefix("/") && !comp.hasPrefix("/usr/") && !comp.hasPrefix("/System/") && !comp.hasPrefix("/bin/") && !comp.hasPrefix("/opt/homebrew/") {
                let url = URL(fileURLWithPath: comp)
                return url.deletingLastPathComponent().path
            }
        }
        return ""
    }
}
