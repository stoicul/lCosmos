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
        detectedAt: Date = Date()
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

    public var isSystemDaemon: Bool {
        category == .system || user == "root" || executablePath.hasPrefix("/System/") || executablePath.hasPrefix("/usr/libexec/")
    }
}
