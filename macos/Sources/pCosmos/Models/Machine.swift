import Foundation

/// One process as the operating system reports it, before any naming or grouping.
public struct RawProcess {
    public var pid: Int32
    public var ppid: Int32 = 0
    public var name: String
    public var command: String = ""
    public var executable: String = ""
    public var workingDirectory: String = ""
    public var user: String = ""
    /// CPU time used since the process started, in 100 ns units.
    public var cpuTime: UInt64 = 0
    /// Usage since the last scan, where 100 is one busy core, like Activity Monitor. Set by `CpuMeter`.
    public var cpu: Double = 0
    public var memory: UInt64 = 0
    /// Unix seconds. With the PID this identifies a process even after PIDs are reused.
    public var startTime: UInt64 = 0

    public init(pid: Int32, name: String) {
        self.pid = pid
        self.name = name
    }
}

/// A socket that accepts connections, or any other socket when `listening` is false.
public struct SocketEntry: Hashable {
    public var pid: Int32
    public var port: Int
    public var address: String
    public var transport: String
    public var listening: Bool

    /// Reachable from other machines, not only from the machine itself.
    public var isPublic: Bool {
        !(address.hasPrefix("127.") || address == "[::1]" || address == "::1" || address == "localhost")
    }
}

public struct HostInfo: Equatable {
    public var hostname = ""
    public var os = ""
    public var cores = 1
    /// Usage of the whole machine, 0 to 100.
    public var cpu = 0.0
    public var totalMemory: UInt64 = 0
    public var usedMemory: UInt64 = 0
    public var uptimeSeconds: UInt64 = 0
    /// Whether the remote account is an administrator. Unknown for this Mac.
    public var elevated: Bool?
}

public struct ScanOptions {
    public var windowSeconds: TimeInterval = 3600
    /// Also list background processes that have no sockets and match no known app.
    public var includeAll = false
    /// Always list these, so tracked processes never drop out of view.
    public var includePids: Set<Int32> = []
    public var includeUDP = false

    public init() {}
}

public struct ScanResult {
    public var host: HostInfo
    public var processes: [ProcessPortInfo]
}

public enum KillMode: String {
    case graceful, force, tree
}

/// A failure that is worded for the person using the app.
public struct MachineError: LocalizedError, Equatable {
    public enum Kind {
        /// The request failed but the connection still works.
        case request, timeout, invalid
        case hostKey, hostKeyChanged, auth, unreachable, notWindows, lost, other
    }

    public let kind: Kind
    public let message: String

    public init(_ kind: Kind, _ message: String) {
        self.kind = kind
        self.message = message
    }

    public var errorDescription: String? { message }
    public var keepsConnection: Bool { [.request, .timeout, .invalid].contains(kind) }
}

/// This Mac or a remote server. The interface works the same with either.
public protocol Machine: AnyObject {
    var history: ProcessHistoryTracker { get }
    func scan(_ options: ScanOptions) async throws -> ScanResult
    func kill(pid: Int32, startTime: UInt64, mode: KillMode) async throws
}

extension DispatchQueue {
    /// Runs blocking work here and waits for it without blocking the caller's thread.
    func perform<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            async { continuation.resume(with: Result { try work() }) }
        }
    }
}
