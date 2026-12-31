import Foundation

/// One row of the list: a process, with one of its listening ports if it has any.
public struct ProcessPortInfo: Identifiable, Hashable {
    public var id: String { "\(pid):\(port)" }

    /// 0 when the process is not listening on a port.
    public let port: Int
    public let pid: Int32
    public var parentPid: Int32 = 0
    /// Unix seconds. With the PID, this identifies a process even after PIDs are reused.
    public var startTime: UInt64 = 0
    public let processName: String
    public var executablePath = ""
    public var commandLine = ""
    public var workingDirectory = ""
    public var user = ""
    public var transportProtocol = ""
    public var localAddress = ""
    /// The port accepts connections from other machines.
    public var isPublic = false
    public var serviceName = ""
    public var category = ServiceCategory.other
    public var serviceDescription = ""
    /// The last folders of the project it runs in, such as "shop/apps/web".
    public var projectFolderName = ""
    /// What it does inside its app, such as "Renderer". Often empty.
    public var role = ""
    public var appGroup = ""
    /// Started with --track-cosmos.
    public var isAutoTracked = false
    /// 100 is one busy core, like Activity Monitor.
    public var cpuPercentage = 0.0
    public var memoryBytes: UInt64 = 0
    public var metrics = ProcessMetrics()

    public static func == (a: Self, b: Self) -> Bool {
        a.id == b.id && a.startTime == b.startTime && a.cpuPercentage == b.cpuPercentage && a.memoryBytes == b.memoryBytes
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(startTime)
    }

    public var isListening: Bool { port > 0 }

    /// Favorites and hidden entries follow the port, or the name when there is no port. PIDs change on every start.
    public var stableKey: String { isListening ? "port:\(port)" : "app:\(processName)" }

    public var isSystem: Bool { category == .system }

    public var displayTitle: String { projectFolderName.isEmpty ? processName : projectFolderName }

    public var urlScheme: String { [443, 8443, 9443, 5986].contains(port) ? "https" : "http" }

    public var formattedMemory: String { Format.bytes(memoryBytes) }
    public var formattedCPU: String { Format.percent(cpuPercentage) }

    public func isSame(as other: ProcessPortInfo) -> Bool {
        pid == other.pid && startTime == other.startTime
    }
}

public enum Format {
    public static func bytes(_ value: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(clamping: value))
    }

    public static func percent(_ value: Double) -> String { String(format: "%.1f%%", value) }

    public static func duration(seconds: Int) -> String { seconds < 60 ? "\(max(0, seconds))s" : "\(seconds / 60)m \(seconds % 60)s" }

    public static func duration(_ seconds: UInt64) -> String {
        let (days, hours, minutes) = (seconds / 86400, seconds % 86400 / 3600, seconds % 3600 / 60)
        if days > 0 { return "\(days)d \(hours)h" }
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }
}

extension Array where Element == ProcessPortInfo {
    /// One entry per process, because a process with several ports has several rows.
    public var byProcess: [ProcessPortInfo] {
        var seen = Set<Int32>()
        return filter { seen.insert($0.pid).inserted }
    }

    public var totalCPU: Double { byProcess.reduce(0) { $0 + $1.cpuPercentage } }
    public var totalMemory: UInt64 { byProcess.reduce(0) { $0 + $1.memoryBytes } }
}
