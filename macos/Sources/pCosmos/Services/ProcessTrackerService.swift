import Foundation
import Combine
import SwiftUI

@MainActor
public final class ProcessTrackerService: ObservableObject {
    public static let shared = ProcessTrackerService()

    @Published public var sessions: [TrackedProcessSession] = []
    @Published public var autoTrackEnabled: Bool {
        didSet {
            defaults.set(autoTrackEnabled, forKey: "pCosmos_AutoTrackEnabled")
        }
    }

    private var sampleTimer: Timer?
    private var autoDetectTimer: Timer?
    private var isSampling = false
    private var isDetecting = false
    private var lastTimes: [Int32: (cpuTime: UInt64, clock: UInt64)] = [:]
    /// Processes whose environment was already checked, because reading it again tells nothing new.
    private var checked: Set<String> = []

    private let storageURL: URL
    private let defaults: UserDefaults

    /// The arguments are for tests, to stay away from real sessions and settings.
    public init(storage: URL? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("pCosmos", isDirectory: true)
        storageURL = storage ?? folder.appendingPathComponent("tracked_sessions.json")
        try? FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        self.autoTrackEnabled = defaults.object(forKey: "pCosmos_AutoTrackEnabled") as? Bool ?? true
        loadPersistedSessions()
        startBackgroundTimers()
    }

    /// Sessions of one machine; nil is this Mac.
    public func sessions(on machine: String?) -> [TrackedProcessSession] {
        sessions.filter { $0.machineId == machine }
    }

    public func isTracking(_ process: ProcessPortInfo, on machine: String?) -> Bool {
        runningSession(of: process, on: machine) != nil
    }

    public func runningSession(of process: ProcessPortInfo, on machine: String?) -> TrackedProcessSession? {
        sessions.first {
            $0.pid == process.pid && $0.machineId == machine && $0.status == .running && ($0.startTime == nil || $0.startTime == process.startTime)
        }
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

    // MARK: - Start / Stop

    @discardableResult
    public func startTracking(process: ProcessPortInfo, on machine: String? = nil, isAutoTracked: Bool = false) -> UUID {
        if let existing = runningSession(of: process, on: machine) { return existing.id }
        let session = TrackedProcessSession(
            pid: process.pid,
            processName: process.processName,
            commandLine: process.commandLine,
            workingDirectory: process.workingDirectory,
            port: process.isListening ? process.port : nil,
            isAutoTracked: isAutoTracked,
            samples: [PerformanceSample(cpuPercent: process.cpuPercentage, memoryBytes: process.memoryBytes)],
            machineId: machine,
            startTime: process.startTime
        )
        sessions.insert(session, at: 0)
        saveSessions()
        return session.id
    }

    public func stopTracking(sessionId: UUID) {
        guard let index = sessions.firstIndex(where: { $0.id == sessionId }), sessions[index].status == .running else { return }
        sessions[index].status = .stopped
        sessions[index].endedAt = Date()
        saveSessions()
    }

    public func clearCompletedSessions(on machine: String?) {
        sessions.removeAll { $0.status != .running && $0.machineId == machine }
        saveSessions()
    }

    public func removeSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        saveSessions()
    }

    public func removeSessions(on machine: String) {
        sessions.removeAll { $0.machineId == machine }
        saveSessions()
    }

    // MARK: - Remote servers

    /// Remote processes are sampled with every scan. Returns the sessions whose process is gone.
    @discardableResult
    public func record(_ processes: [ProcessPortInfo], on machine: String) -> [TrackedProcessSession] {
        let byPid = Dictionary(processes.map { ($0.pid, $0) }, uniquingKeysWith: { a, _ in a })
        var ended: [TrackedProcessSession] = []
        for i in sessions.indices where sessions[i].machineId == machine && sessions[i].status == .running {
            if let p = byPid[sessions[i].pid], sessions[i].startTime == nil || sessions[i].startTime == p.startTime {
                append(PerformanceSample(cpuPercent: p.cpuPercentage, memoryBytes: p.memoryBytes), to: i)
            } else {
                sessions[i].status = .completed(exitCode: 0)
                sessions[i].endedAt = Date()
                ended.append(sessions[i])
            }
        }
        if !ended.isEmpty { saveSessions() }
        return ended
    }

    // MARK: - This Mac

    private func startBackgroundTimers() {
        sampleTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.sampleLocalProcesses() }
        }
        autoDetectTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.detectMarkedProcesses() }
        }
    }

    /// Up to an hour of samples, one per second.
    private func append(_ sample: PerformanceSample, to index: Int) {
        sessions[index].samples.append(sample)
        if sessions[index].samples.count > 3600 { sessions[index].samples.removeFirst() }
    }

    private struct Reading {
        let cpuTime: UInt64
        let clock: UInt64
        let average: Double
        let memory: UInt64
        let startTime: UInt64
    }

    private func sampleLocalProcesses() async {
        let pids = Set(sessions.filter { $0.status == .running && $0.machineId == nil }.map(\.pid))
        guard !isSampling, !pids.isEmpty else { return }
        isSampling = true
        defer { isSampling = false }
        // ps takes a moment, so it stays off the thread that draws the window.
        let readings = await Task.detached { Self.read(pids) }.value

        for id in sessions.filter({ $0.status == .running && $0.machineId == nil && pids.contains($0.pid) }).map(\.id) {
            guard let i = sessions.firstIndex(where: { $0.id == id }) else { continue }
            let pid = sessions[i].pid
            if let r = readings[pid], sessions[i].startTime == nil || sessions[i].startTime == r.startTime {
                var cpu = r.average
                if let last = lastTimes[pid], r.clock > last.clock, r.cpuTime >= last.cpuTime {
                    cpu = Double(r.cpuTime - last.cpuTime) / Double(r.clock - last.clock) * 100
                }
                lastTimes[pid] = (r.cpuTime, r.clock)
                append(PerformanceSample(cpuPercent: cpu, memoryBytes: r.memory), to: i)
            } else {
                lastTimes[pid] = nil
                sessions[i].status = .completed(exitCode: 0)
                sessions[i].endedAt = Date()
                saveSessions()
                explainExit(of: sessions[i])
            }
        }
        if Int(Date().timeIntervalSince1970) % 10 == 0 { saveSessions() }
    }

    nonisolated private static func read(_ pids: Set<Int32>) -> [Int32: Reading] {
        let list = pids.map(String.init).joined(separator: ",")
        var out: [Int32: Reading] = [:]
        for line in Shell.run("/bin/ps", ["-p", list, "-o", "pid=,rss=,time=,%cpu="]).split(separator: "\n") {
            let fields = line.split(separator: " ")
            guard fields.count >= 4, let pid = Int32(fields[0]), let entry = Kernel.process(pid) else { continue }
            out[pid] = Reading(
                cpuTime: LocalMachine.parseTime(fields[2]),
                clock: LocalMachine.clock(),
                average: Double(fields[3]) ?? 0,
                memory: (UInt64(fields[1]) ?? 0) * 1024,
                startTime: entry.startTime
            )
        }
        return out
    }

    /// Looks for signs of a crash in the system log. That can take seconds, so the session is updated afterwards.
    private func explainExit(of session: TrackedProcessSession) {
        Task {
            let lines = await Task.detached {
                Shell.run("/usr/bin/log", ["show", "--predicate", "processID == \(session.pid)", "--info", "--last", "1m", "--style", "compact"])
                    .split(separator: "\n").dropFirst().map(String.init)
            }.value
            guard let i = sessions.firstIndex(where: { $0.id == session.id }) else { return }
            let has = { (line: String, words: [String]) in words.contains { line.localizedCaseInsensitiveContains($0) } }
            let errors = lines.filter { has($0, ["error", "fail", "fault", "fatal", "crash", "exception"]) }
            sessions[i].errorLogs = errors.isEmpty ? Array(lines.suffix(10)) : Array(errors.suffix(20))
            if errors.contains(where: { has($0, ["crash", "fatal", "uncaught exception"]) }) {
                sessions[i].status = .crashed(reason: "see the log lines")
            }
            saveSessions()
        }
    }

    // MARK: - Processes marked with PCOSMOS_TRACK (LOCAL_COSMOS_TRACK still works)

    private func detectMarkedProcesses() async {
        guard autoTrackEnabled, !isDetecting else { return }
        isDetecting = true
        defer { isDetecting = false }
        let seen = checked
        let (found, all) = await Task.detached { Self.findMarked(except: seen) }.value
        checked = all
        for process in found where !isTracking(process, on: nil) {
            startTracking(process: process, isAutoTracked: true)
        }
    }

    nonisolated static func isMarked(_ commandWithEnvironment: String) -> Bool {
        commandWithEnvironment.split(separator: " ").contains { ["PCOSMOS_TRACK=1", "LOCAL_COSMOS_TRACK=1", "--track-cosmos"].contains($0) }
    }

    nonisolated private static func findMarked(except seen: Set<String>) -> (found: [ProcessPortInfo], all: Set<String>) {
        let key = { (e: Kernel.Entry) in "\(e.pid):\(e.startTime)" }
        let entries = Kernel.allProcesses().filter { $0.pid > 1 && $0.pid != getpid() }
        let all = Set(entries.map(key))
        let fresh = Dictionary(entries.filter { !seen.contains(key($0)) }.map { ($0.pid, $0) }, uniquingKeysWith: { a, _ in a })
        guard !fresh.isEmpty else { return ([], all) }
        let list = fresh.keys.map(String.init).joined(separator: ",")

        // -E adds the environment of processes this account owns.
        var marked: [Int32] = []
        for line in Shell.run("/bin/ps", ["-wwE", "-p", list, "-o", "pid=,command="]).split(separator: "\n") {
            if let (fields, rest) = LocalMachine.split(line, fields: 1), let pid = Int32(fields[0]), isMarked(rest) { marked.append(pid) }
        }
        guard !marked.isEmpty else { return ([], all) }

        let folders = LocalMachine.workingDirectories(marked)
        let found = marked.compactMap { pid -> ProcessPortInfo? in
            let path = Shell.run("/bin/ps", ["-p", "\(pid)", "-o", "comm="]).trimmingCharacters(in: .whitespacesAndNewlines)
            let command = Shell.run("/bin/ps", ["-ww", "-p", "\(pid)", "-o", "command="]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !path.isEmpty else { return nil }
            var p = ProcessPortInfo(port: 0, pid: pid, processName: (path as NSString).lastPathComponent)
            p.startTime = fresh[pid]?.startTime ?? 0
            p.commandLine = command
            p.workingDirectory = folders[pid] ?? ""
            return p
        }
        return (found, all)
    }
}
