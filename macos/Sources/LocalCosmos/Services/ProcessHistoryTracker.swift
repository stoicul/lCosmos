import Foundation

public struct ProcessMetricSample: Codable {
    public let timestamp: Date
    public let memoryBytes: UInt64
    public let cpuPercentage: Double

    public init(timestamp: Date = Date(), memoryBytes: UInt64, cpuPercentage: Double) {
        self.timestamp = timestamp
        self.memoryBytes = memoryBytes
        self.cpuPercentage = cpuPercentage
    }
}

public final class ProcessHistoryTracker {
    public static let shared = ProcessHistoryTracker()

    private var history: [Int32: [ProcessMetricSample]] = [:]
    private let lock = NSLock()

    public init() {}

    /// Record a new sample for a PID
    public func recordSample(pid: Int32, memoryBytes: UInt64, cpuPercentage: Double, maxWindowSeconds: TimeInterval = 3600) {
        lock.lock()
        defer { lock.unlock() }

        let now = Date()
        let cutoff = now.addingTimeInterval(-maxWindowSeconds)

        var samples = history[pid] ?? []
        samples.append(ProcessMetricSample(timestamp: now, memoryBytes: memoryBytes, cpuPercentage: cpuPercentage))

        // Prune samples older than max window
        samples = samples.filter { $0.timestamp >= cutoff }
        history[pid] = samples
    }

    /// Calculate rolling metrics for a PID over a specific window in seconds
    public func getMetrics(pid: Int32, windowSeconds: TimeInterval = 3600) -> (avgMemory: UInt64, avgCPU: Double, peakMemory: UInt64, peakCPU: Double, score: Double, sampleCount: Int) {
        lock.lock()
        defer { lock.unlock() }

        let cutoff = Date().addingTimeInterval(-windowSeconds)
        guard let allSamples = history[pid] else {
            return (0, 0.0, 0, 0.0, 0.0, 0)
        }

        let samples = allSamples.filter { $0.timestamp >= cutoff }
        guard !samples.isEmpty else {
            return (0, 0.0, 0, 0.0, 0.0, 0)
        }

        let totalMem = samples.reduce(0) { $0 + $1.memoryBytes }
        let totalCPU = samples.reduce(0.0) { $0 + $1.cpuPercentage }
        let count = Double(samples.count)

        let avgMem = UInt64(Double(totalMem) / count)
        let avgCPU = totalCPU / count

        let peakMem = samples.map { $0.memoryBytes }.max() ?? avgMem
        let peakCPU = samples.map { $0.cpuPercentage }.max() ?? avgCPU

        // Composite scoring formula:
        // (Avg Memory in MB * 1.0) + (Avg CPU% * 25.0) + (Peak Memory in MB * 0.2) + (Peak CPU% * 5.0)
        let avgMemMB = Double(avgMem) / (1024 * 1024)
        let peakMemMB = Double(peakMem) / (1024 * 1024)
        let score = (avgMemMB * 1.0) + (avgCPU * 25.0) + (peakMemMB * 0.2) + (peakCPU * 5.0)

        return (avgMem, avgCPU, peakMem, peakCPU, score, samples.count)
    }

    /// Clean up PIDs that no longer exist
    public func pruneDeadPids(activePids: Set<Int32>) {
        lock.lock()
        defer { lock.unlock() }

        let trackedPids = Array(history.keys)
        for pid in trackedPids {
            if !activePids.contains(pid) {
                history.removeValue(forKey: pid)
            }
        }
    }
}
