import Foundation
import SwiftUI

public struct PerformanceSample: Identifiable, Codable, Hashable {
    public var id: Date { timestamp }
    public let timestamp: Date
    public let cpuPercent: Double
    public let memoryBytes: UInt64

    public init(timestamp: Date = Date(), cpuPercent: Double, memoryBytes: UInt64) {
        self.timestamp = timestamp
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
    }

    public var formattedMemory: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(memoryBytes))
    }
}

public enum TrackedStatus: Hashable, Codable {
    case running
    case completed(exitCode: Int32)
    case crashed(reason: String)
    case stopped

    public var title: String {
        switch self {
        case .running:
            return "Running"
        case .completed(let code):
            // The exit code of another program's process is not known, so 0 only means "no sign of a crash".
            return code == 0 ? "Exited" : "Exited (\(code))"
        case .crashed(let reason):
            return "Crashed: \(reason)"
        case .stopped:
            return "Stopped by User"
        }
    }

    public var color: Color {
        switch self {
        case .running:
            return Color(red: 0.06, green: 0.78, blue: 0.50) // Emerald Green
        case .completed(let code):
            return code == 0 ? Color.blue : Color.orange
        case .crashed:
            return Color.red
        case .stopped:
            return Color.secondary
        }
    }

    public var iconName: String {
        switch self {
        case .running:
            return "bolt.fill"
        case .completed(let code):
            return code == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
        case .crashed:
            return "xmark.octagon.fill"
        case .stopped:
            return "stop.circle.fill"
        }
    }
}

public struct TrackedProcessSession: Identifiable, Hashable, Codable {
    public let id: UUID
    public let pid: Int32
    public let processName: String
    public let commandLine: String
    public let workingDirectory: String
    public let port: Int?
    public let isAutoTracked: Bool
    public let startedAt: Date
    public var endedAt: Date?
    public var status: TrackedStatus
    public var samples: [PerformanceSample]
    public var errorLogs: [String]
    /// The server it runs on, or nil for this Mac. Both are missing in sessions saved by older versions.
    public var machineId: String?
    public var startTime: UInt64?

    public init(
        id: UUID = UUID(),
        pid: Int32,
        processName: String,
        commandLine: String = "",
        workingDirectory: String = "",
        port: Int? = nil,
        isAutoTracked: Bool = false,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        status: TrackedStatus = .running,
        samples: [PerformanceSample] = [],
        errorLogs: [String] = [],
        machineId: String? = nil,
        startTime: UInt64? = nil
    ) {
        self.id = id
        self.pid = pid
        self.processName = processName
        self.commandLine = commandLine
        self.workingDirectory = workingDirectory
        self.port = port
        self.isAutoTracked = isAutoTracked
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.status = status
        self.samples = samples
        self.errorLogs = errorLogs
        self.machineId = machineId
        self.startTime = startTime
    }

    public var duration: TimeInterval {
        let end = endedAt ?? Date()
        return max(0, end.timeIntervalSince(startedAt))
    }

    public var formattedDuration: String {
        let seconds = Int(duration)
        let mins = seconds / 60
        let secs = seconds % 60
        if mins > 0 {
            return "\(mins)m \(secs)s"
        }
        return "\(secs)s"
    }

    public var currentCpu: Double {
        samples.last?.cpuPercent ?? 0.0
    }

    public var currentMemoryBytes: UInt64 {
        samples.last?.memoryBytes ?? 0
    }

    public var peakCpu: Double {
        samples.map { $0.cpuPercent }.max() ?? 0.0
    }

    public var avgCpu: Double {
        guard !samples.isEmpty else { return 0.0 }
        let total = samples.reduce(0.0) { $0 + $1.cpuPercent }
        return total / Double(samples.count)
    }

    public var peakMemoryBytes: UInt64 {
        samples.map { $0.memoryBytes }.max() ?? 0
    }

    public var avgMemoryBytes: UInt64 {
        guard !samples.isEmpty else { return 0 }
        let total = samples.reduce(UInt64(0)) { $0 + $1.memoryBytes }
        return total / UInt64(samples.count)
    }

    public var formattedPeakMemory: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(peakMemoryBytes))
    }

    public var formattedAvgMemory: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(avgMemoryBytes))
    }

    public var formattedCurrentMemory: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(currentMemoryBytes))
    }

    public var projectTitle: String {
        if !workingDirectory.isEmpty && workingDirectory != "/" {
            let parts = workingDirectory.components(separatedBy: "/").filter { !$0.isEmpty }
            let generic: Set<String> = ["users", "personal", "projects", "work", "developer", "repos", "workspace", "src", "poc"]
            let candidates = parts.filter { !generic.contains($0.lowercased()) }
            if !candidates.isEmpty {
                return candidates.suffix(2).joined(separator: "/")
            }
        }
        return processName
    }
}
