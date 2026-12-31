import Foundation

public struct ProcessMetrics {
    public var avgMemory: UInt64 = 0
    public var avgCPU = 0.0
    public var peakMemory: UInt64 = 0
    public var peakCPU = 0.0
    public var score = 0.0
    public var sampleCount = 0
}

/// CPU and memory of each listed process over the last two hours. Every machine has its own.
public final class ProcessHistoryTracker {
    private struct Entry {
        var startTime: UInt64
        var samples: [PerformanceSample] = []
    }

    private static let keepSeconds: TimeInterval = 7200
    private var entries: [Int32: Entry] = [:]
    private let lock = NSLock()

    public init() {}

    public func record(pid: Int32, startTime: UInt64, cpu: Double, memory: UInt64, at now: Date = Date()) {
        lock.lock()
        defer { lock.unlock() }
        // A different start time means the PID was reused.
        if entries[pid]?.startTime != startTime { entries[pid] = Entry(startTime: startTime) }
        entries[pid]?.samples.append(PerformanceSample(timestamp: now, cpuPercent: cpu, memoryBytes: memory))
        let cutoff = now.addingTimeInterval(-Self.keepSeconds)
        if let old = entries[pid]?.samples.prefix(while: { $0.timestamp < cutoff }).count, old > 0 {
            entries[pid]?.samples.removeFirst(old)
        }
    }

    public func samples(pid: Int32, windowSeconds: TimeInterval) -> [PerformanceSample] {
        lock.lock()
        defer { lock.unlock() }
        let cutoff = Date().addingTimeInterval(-windowSeconds)
        return entries[pid]?.samples.filter { $0.timestamp >= cutoff } ?? []
    }

    public func metrics(pid: Int32, windowSeconds: TimeInterval) -> ProcessMetrics {
        let samples = samples(pid: pid, windowSeconds: windowSeconds)
        guard !samples.isEmpty else { return ProcessMetrics() }
        var m = ProcessMetrics(sampleCount: samples.count)
        let count = Double(samples.count)
        m.avgMemory = UInt64(samples.reduce(0.0) { $0 + Double($1.memoryBytes) } / count)
        m.avgCPU = samples.reduce(0.0) { $0 + $1.cpuPercent } / count
        m.peakMemory = samples.map(\.memoryBytes).max() ?? 0
        m.peakCPU = samples.map(\.cpuPercent).max() ?? 0
        // One busy core weighs as much as 2.5 GB of memory.
        let mb = { (bytes: UInt64) in Double(bytes) / 1_048_576 }
        m.score = mb(m.avgMemory) + m.avgCPU * 25 + mb(m.peakMemory) * 0.2 + m.peakCPU * 5
        return m
    }

    public func keepOnly(_ pids: Set<Int32>) {
        lock.lock()
        defer { lock.unlock() }
        entries = entries.filter { pids.contains($0.key) }
    }
}
