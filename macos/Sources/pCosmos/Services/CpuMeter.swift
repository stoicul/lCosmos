import Foundation

/// Systems report CPU time used so far, so usage is the difference between two scans.
public struct CpuMeter {
    private struct Key: Hashable {
        let pid: Int32
        let start: UInt64
    }

    private var ticks: UInt64 = 0
    private var idle: UInt64 = 0
    private var times: [Key: UInt64] = [:]

    public init() {}

    /// Whether an earlier scan exists to compare with.
    public var isPrimed: Bool { ticks > 0 }

    /// Fills in `cpu` for each process and returns the usage of the whole machine, 0 to 100.
    /// `ticks` is a clock and `idle` the idle time of all cores together, both in 100 ns units.
    public mutating func measure(ticks now: UInt64, idle nowIdle: UInt64, cores: Int, processes: inout [RawProcess]) -> Double {
        let elapsed = isPrimed && now > ticks ? Double(now - ticks) : 0
        let limit = 100 * Double(max(cores, 1))
        for i in processes.indices {
            let p = processes[i]
            // A process that started since the last scan used all of its time in between.
            let before = times[Key(pid: p.pid, start: p.startTime)] ?? 0
            let used = p.cpuTime > before ? Double(p.cpuTime - before) : 0
            processes[i].cpu = elapsed > 0 ? min(used / elapsed * 100, limit) : 0
        }
        let idleUsed = nowIdle > idle ? Double(nowIdle - idle) : 0
        let machine = elapsed > 0 ? min(max(100 - idleUsed / elapsed * 100 / Double(max(cores, 1)), 0), 100) : 0
        times = Dictionary(processes.map { (Key(pid: $0.pid, start: $0.startTime), $0.cpuTime) }, uniquingKeysWith: { a, _ in a })
        (ticks, idle) = (now, nowIdle)
        return machine
    }
}
