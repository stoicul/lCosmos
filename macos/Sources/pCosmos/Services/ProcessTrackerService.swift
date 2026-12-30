import Foundation
import Combine
import SwiftUI

@MainActor
public final class ProcessTrackerService: ObservableObject {
    public static let shared = ProcessTrackerService()

    @Published public var sessions: [TrackedProcessSession] = []
    @Published public var autoTrackEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoTrackEnabled, forKey: "pCosmos_AutoTrackEnabled")
        }
    }

    private var sampleTimer: Timer?
    private var autoDetectTimer: Timer?
    private let lock = NSLock()
    private var trackedPids: Set<Int32> = []

    private let storageURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("pCosmos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tracked_sessions.json")
    }()

    public init() {
        self.autoTrackEnabled = UserDefaults.standard.object(forKey: "pCosmos_AutoTrackEnabled") as? Bool ?? true
        loadPersistedSessions()
        startBackgroundTimers()
    }

    public var activeSessionsCount: Int {
        sessions.filter { $0.status == .running }.count
    }

    public func isTracking(pid: Int32) -> Bool {
        return sessions.contains { $0.pid == pid && $0.status == .running }
    }

    public func session(for id: UUID) -> TrackedProcessSession? {
        sessions.first { $0.id == id }
    }

    // MARK: - Persistence Engine

    private func loadPersistedSessions() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
        do {
            let data = try Data(contentsOf: storageURL)
            let loaded = try JSONDecoder().decode([TrackedProcessSession].self, from: data)
            // If the app was terminated while sessions were running, mark them as completed/stopped
            self.sessions = loaded.map { s in
                var mod = s
                if mod.status == .running {
                    mod.status = .stopped
                    mod.endedAt = mod.endedAt ?? Date()
                }
                return mod
            }
        } catch {
            print("Failed to load tracking sessions: \(error.localizedDescription)")
        }
    }

    public func saveSessions() {
        do {
            let data = try JSONEncoder().encode(sessions)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            print("Failed to save tracking sessions: \(error.localizedDescription)")
        }
    }

    // MARK: - Manual Start / Stop Tracking

    @discardableResult
    public func startTracking(
        pid: Int32,
        processName: String,
        commandLine: String = "",
        workingDirectory: String = "",
        port: Int? = nil,
        isAutoTracked: Bool = false
    ) -> UUID {
        // If already tracking this PID, return existing session ID
        if let existing = sessions.first(where: { $0.pid == pid && $0.status == .running }) {
            return existing.id
        }

        let newSession = TrackedProcessSession(
            pid: pid,
            processName: processName,
            commandLine: commandLine,
            workingDirectory: workingDirectory,
            port: port,
            isAutoTracked: isAutoTracked,
            startedAt: Date(),
            status: .running
        )

        sessions.insert(newSession, at: 0)
        trackedPids.insert(pid)
        saveSessions()

        // Take initial sample immediately
        sampleTrackedProcesses()
        return newSession.id
    }

    public func startTracking(process: ProcessPortInfo) {
        startTracking(
            pid: process.pid,
            processName: process.processName,
            commandLine: process.commandLine,
            workingDirectory: process.workingDirectory,
            port: process.port,
            isAutoTracked: false
        )
    }

    public func stopTracking(sessionId: UUID) {
        guard let index = sessions.firstIndex(where: { $0.id == sessionId }) else { return }
        if sessions[index].status == .running {
            sessions[index].status = .stopped
            sessions[index].endedAt = Date()
            trackedPids.remove(sessions[index].pid)
            saveSessions()
        }
    }

    public func clearCompletedSessions() {
        sessions.removeAll { $0.status != .running }
        saveSessions()
    }

    public func removeSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        saveSessions()
    }

    // MARK: - Background Sampler & Lifecycle Engine

    private func startBackgroundTimers() {
        sampleTimer?.invalidate()
        sampleTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.sampleTrackedProcesses()
            }
        }

        autoDetectTimer?.invalidate()
        autoDetectTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scanForAutoTrackProcesses()
            }
        }
    }

    private func sampleTrackedProcesses() {
        let runningIndices = sessions.indices.filter { sessions[$0].status == .running }
        guard !runningIndices.isEmpty else { return }

        let runningPids = runningIndices.map { sessions[$0].pid }
        let pidArg = runningPids.map { "\($0)" }.joined(separator: ",")

        let output = runCommand(executable: "/bin/ps", arguments: ["-p", pidArg, "-o", "pid=,%cpu=,rss="])
        var currentActiveMap: [Int32: (cpu: Double, rssBytes: UInt64)] = [:]

        let lines = output.split(whereSeparator: \.isNewline)
        for line in lines {
            let tokens = line.trimmingCharacters(in: .whitespaces).components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard tokens.count >= 3,
                  let pid = Int32(tokens[0]),
                  let cpu = Double(tokens[1]),
                  let rssKb = UInt64(tokens[2]) else { continue }
            currentActiveMap[pid] = (cpu: cpu, rssBytes: rssKb * 1024)
        }

        let now = Date()
        var didChange = false

        for idx in runningIndices {
            let pid = sessions[idx].pid
            if let metrics = currentActiveMap[pid] {
                // Process is alive: append performance sample (capped at 3600 samples = 1 hour)
                let sample = PerformanceSample(timestamp: now, cpuPercent: metrics.cpu, memoryBytes: metrics.rssBytes)
                sessions[idx].samples.append(sample)
                if sessions[idx].samples.count > 3600 {
                    sessions[idx].samples.removeFirst()
                }
                didChange = true
            } else {
                // Process has terminated: capture crash/exit diagnostics
                handleProcessTermination(sessionIndex: idx)
                didChange = true
            }
        }

        // Periodic persist every 10 samples
        if didChange && Int(now.timeIntervalSince1970) % 10 == 0 {
            saveSessions()
        }
    }

    private func handleProcessTermination(sessionIndex: Int) {
        var session = sessions[sessionIndex]
        session.endedAt = Date()

        // Check if there are diagnostic crash logs in unified logging
        let logs = fetchRecentProcessLogs(pid: session.pid, processName: session.processName)
        session.errorLogs = logs

        // Determine if terminated cleanly or crashed
        let hasErrorLog = logs.contains { $0.localizedCaseInsensitiveContains("crash") || $0.localizedCaseInsensitiveContains("fatal") || $0.localizedCaseInsensitiveContains("exception") || $0.localizedCaseInsensitiveContains("signal") }

        if hasErrorLog {
            session.status = .crashed(reason: "Process terminated unexpectedly")
        } else {
            session.status = .completed(exitCode: 0)
        }

        trackedPids.remove(session.pid)
        sessions[sessionIndex] = session
        saveSessions()
    }

    private func fetchRecentProcessLogs(pid: Int32, processName: String) -> [String] {
        let predicate = "processID == \(pid)"
        let logOutput = runCommand(executable: "/usr/bin/log", arguments: ["show", "--predicate", predicate, "--info", "--last", "1m", "--style", "compact"])
        
        let lines = logOutput.split(whereSeparator: \.isNewline).map { String($0) }
        let errorLines = lines.filter { line in
            let lower = line.lowercased()
            return lower.contains("error") || lower.contains("fail") || lower.contains("fault") || lower.contains("fatal") || lower.contains("sig") || lower.contains("crash") || lower.contains("exception")
        }

        if !errorLines.isEmpty {
            return Array(errorLines.suffix(20))
        }

        if !lines.isEmpty {
            return Array(lines.suffix(10))
        }

        return ["Process exited cleanly."]
    }

    // MARK: - Auto-Detection of PCOSMOS_TRACK (LOCAL_COSMOS_TRACK still works)

    private func scanForAutoTrackProcesses() {
        guard autoTrackEnabled else { return }

        let output = runCommand(executable: "/bin/ps", arguments: ["-eo", "pid=,comm=,args="])
        let lines = output.split(whereSeparator: \.isNewline)

        for line in lines {
            let str = String(line).trimmingCharacters(in: .whitespaces)
            guard str.contains("PCOSMOS_TRACK") || str.contains("LOCAL_COSMOS_TRACK") || str.contains("--track-cosmos") || str.contains("COSMOS_TRACK=1") else { continue }
            
            // Avoid tracking our own app or grep/ps commands
            guard !str.contains("pCosmos.app"), !str.contains("ps -eo"), !str.contains("grep") else { continue }

            let tokens = str.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard tokens.count >= 2, let pid = Int32(tokens[0]) else { continue }

            if !isTracking(pid: pid) {
                let procName = URL(fileURLWithPath: tokens[1]).lastPathComponent
                let cmdArgs = tokens.dropFirst(2).joined(separator: " ")
                
                // Get CWD
                let cwdOutput = runCommand(executable: "/usr/sbin/lsof", arguments: ["-a", "-d", "cwd", "-Fn", "-p", "\(pid)"])
                let cwd = cwdOutput.components(separatedBy: "\n").first(where: { $0.hasPrefix("n") })?.dropFirst() ?? ""

                self.startTracking(
                    pid: pid,
                    processName: procName,
                    commandLine: "\(tokens[1]) \(cmdArgs)",
                    workingDirectory: String(cwd),
                    port: nil,
                    isAutoTracked: true
                )
            }
        }
    }

    private func runCommand(executable: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
