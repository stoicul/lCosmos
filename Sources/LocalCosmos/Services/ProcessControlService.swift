import Foundation

public enum ProcessKillSignal: Int32 {
    case terminate = 15 // SIGTERM
    case kill = 9       // SIGKILL
}

public enum ProcessControlResult {
    case success(pid: Int32, signal: ProcessKillSignal)
    case failure(pid: Int32, error: String)
}

public final class ProcessControlService {
    public static let shared = ProcessControlService()

    private init() {}

    /// Kill a single process with specified signal (SIGTERM or SIGKILL)
    @discardableResult
    public func killProcess(pid: Int32, force: Bool = false) -> ProcessControlResult {
        let signal: ProcessKillSignal = force ? .kill : .terminate
        let result = kill(pid, signal.rawValue)

        if result == 0 {
            return .success(pid: pid, signal: signal)
        } else {
            let errorMsg = String(cString: strerror(errno))
            return .failure(pid: pid, error: errorMsg)
        }
    }

    /// Kill a process tree (finds all child processes and terminates them as well)
    public func killProcessTree(pid: Int32, force: Bool = false) -> [ProcessControlResult] {
        var results: [ProcessControlResult] = []
        let children = getChildPids(parentPid: pid)

        for child in children {
            results.append(killProcess(pid: child, force: force))
        }

        results.append(killProcess(pid: pid, force: force))
        return results
    }

    /// Find child process IDs using pgrep
    private func getChildPids(parentPid: Int32) -> [Int32] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-P", "\(parentPid)"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()

            guard let output = String(data: data, encoding: .utf8) else { return [] }
            return output.split(whereSeparator: \.isNewline).compactMap { Int32($0.trimmingCharacters(in: .whitespaces)) }
        } catch {
            return []
        }
    }
}
