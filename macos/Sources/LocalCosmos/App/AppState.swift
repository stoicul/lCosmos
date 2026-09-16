import SwiftUI
import Combine
import UserNotifications

@MainActor
public final class AppState: ObservableObject {
    @Published public var processes: [ProcessPortInfo] = []
    @Published public var isLoading: Bool = false
    @Published public var searchQuery: String = ""
    @Published public var selectedCategory: ServiceCategory = .all
    @Published public var hideSystemProcesses: Bool {
        didSet { UserDefaults.standard.set(hideSystemProcesses, forKey: "LocalCosmos_HideSystemProcesses") }
    }
    @Published public var showHiddenPorts: Bool {
        didSet { UserDefaults.standard.set(showHiddenPorts, forKey: "LocalCosmos_ShowHiddenPorts") }
    }
    @Published public var autoRefreshInterval: Double {
        didSet { UserDefaults.standard.set(autoRefreshInterval, forKey: "LocalCosmos_AutoRefreshInterval") }
    }
    @Published public var selectedProcess: ProcessPortInfo?
    @Published public var statusMessage: String?
    @Published public var activePortCount: Int = 0

    // Top Consumers Stability & Window Settings
    @Published public var liveTopConsumersUpdate: Bool {
        didSet { UserDefaults.standard.set(liveTopConsumersUpdate, forKey: "LocalCosmos_LiveTopConsumersUpdate") }
    }
    @Published public var historyWindowMinutes: Int {
        didSet { UserDefaults.standard.set(historyWindowMinutes, forKey: "LocalCosmos_HistoryWindowMinutes") }
    }
    private var cachedTopConsumersSnapshot: [ProcessPortInfo] = []
    private var lastTopConsumersComputeTime: Date = .distantPast

    // Resource Alert Settings
    @Published public var enableResourceAlerts: Bool {
        didSet { UserDefaults.standard.set(enableResourceAlerts, forKey: "LocalCosmos_EnableResourceAlerts") }
    }
    @Published public var cpuAlertThreshold: Double {
        didSet { UserDefaults.standard.set(cpuAlertThreshold, forKey: "LocalCosmos_CpuAlertThreshold") }
    }
    @Published public var memoryAlertThresholdMB: Double {
        didSet { UserDefaults.standard.set(memoryAlertThresholdMB, forKey: "LocalCosmos_MemoryAlertThresholdMB") }
    }
    @Published public var recentHighUsageAlert: String?

    // Process Performance & Crash Tracker Service
    @Published public var trackerService = ProcessTrackerService.shared

    private var lastNotifiedTimes: [Int32: Date] = [:] // PID -> Date of last alert

    private var hiddenPortKeys: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "LocalCosmos_HiddenKeys") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "LocalCosmos_HiddenKeys") }
    }

    private var favoritePortKeys: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "LocalCosmos_FavoriteKeys") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "LocalCosmos_FavoriteKeys") }
    }

    private var timerCancellable: AnyCancellable?

    public init() {
        self.hideSystemProcesses = UserDefaults.standard.object(forKey: "LocalCosmos_HideSystemProcesses") as? Bool ?? false
        self.showHiddenPorts = UserDefaults.standard.object(forKey: "LocalCosmos_ShowHiddenPorts") as? Bool ?? false
        self.autoRefreshInterval = UserDefaults.standard.object(forKey: "LocalCosmos_AutoRefreshInterval") as? Double ?? 3.0
        self.liveTopConsumersUpdate = UserDefaults.standard.object(forKey: "LocalCosmos_LiveTopConsumersUpdate") as? Bool ?? false
        self.historyWindowMinutes = UserDefaults.standard.object(forKey: "LocalCosmos_HistoryWindowMinutes") as? Int ?? 60
        self.enableResourceAlerts = UserDefaults.standard.object(forKey: "LocalCosmos_EnableResourceAlerts") as? Bool ?? true
        self.cpuAlertThreshold = UserDefaults.standard.object(forKey: "LocalCosmos_CpuAlertThreshold") as? Double ?? 80.0
        self.memoryAlertThresholdMB = UserDefaults.standard.object(forKey: "LocalCosmos_MemoryAlertThresholdMB") as? Double ?? 1500.0

        requestNotificationPermission()
        setupTimer()
        Task {
            await refresh()
        }
    }

    public func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    public func setupTimer() {
        timerCancellable?.cancel()
        guard autoRefreshInterval > 0 else { return }

        timerCancellable = Timer.publish(every: autoRefreshInterval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self = self else { return }
                Task {
                    await self.refresh(silent: true)
                }
            }
    }

    public func refresh(silent: Bool = false) async {
        if !silent {
            isLoading = true
        }

        let scanned = await PortScannerService.shared.scanListeningPorts()
        let hKeys = hiddenPortKeys
        let fKeys = favoritePortKeys
        let windowSecs = TimeInterval(historyWindowMinutes * 60)

        // 1. Record metrics in History Tracker and attach rolling averages
        var activePids = Set<Int32>()
        for item in scanned {
            activePids.insert(item.pid)
            ProcessHistoryTracker.shared.recordSample(
                pid: item.pid,
                memoryBytes: item.memoryBytes,
                cpuPercentage: item.cpuPercentage,
                maxWindowSeconds: 7200 // keep up to 2 hours history
            )
        }
        ProcessHistoryTracker.shared.pruneDeadPids(activePids: activePids)

        // 2. Map enriched items with average metrics
        let mapped = scanned.map { info -> ProcessPortInfo in
            var copy = info
            copy.isHidden = hKeys.contains("\(info.pid):\(info.port)") || hKeys.contains("port:\(info.port)")
            copy.isFavorite = fKeys.contains("\(info.pid):\(info.port)") || fKeys.contains("port:\(info.port)")

            let m = ProcessHistoryTracker.shared.getMetrics(pid: info.pid, windowSeconds: windowSecs)
            copy.avgMemoryBytes = m.avgMemory
            copy.avgCpuPercentage = m.avgCPU
            copy.peakMemoryBytes = m.peakMemory
            copy.peakCpuPercentage = m.peakCPU
            copy.compositeScore = m.score
            copy.sampleCount = m.sampleCount
            return copy
        }

        self.processes = mapped
        self.activePortCount = mapped.filter { !$0.isHidden && (!hideSystemProcesses || !$0.isSystemDaemon) }.count
        self.isLoading = false

        // Check for runaway / high resource consumption
        if enableResourceAlerts {
            checkHighResourceUsage(processes: mapped)
        }
    }

    private func checkHighResourceUsage(processes: [ProcessPortInfo]) {
        let now = Date()
        let thresholdBytes = UInt64(memoryAlertThresholdMB * 1024 * 1024)

        for proc in processes {
            if proc.isSystemDaemon { continue }

            let isHighMemory = proc.memoryBytes >= thresholdBytes
            let isHighCPU = proc.cpuPercentage >= cpuAlertThreshold

            if isHighMemory || isHighCPU {
                // Cooldown: alert at most once per 2 minutes per PID
                if let lastAlert = lastNotifiedTimes[proc.pid], now.timeIntervalSince(lastAlert) < 120 {
                    continue
                }

                lastNotifiedTimes[proc.pid] = now
                var reasons: [String] = []
                if isHighCPU { reasons.append(String(format: "%.1f%% CPU", proc.cpuPercentage)) }
                if isHighMemory { reasons.append(proc.formattedMemory) }
                let reasonText = reasons.joined(separator: ", ")

                let alertMsg = "\(proc.displayTitle) (PID \(proc.pid)) is consuming \(reasonText)"
                self.recentHighUsageAlert = alertMsg
                self.showStatus("🚨 Critical: \(alertMsg)")

                sendSystemNotification(
                    title: "🚨 Critical System Resource Alert: \(proc.displayTitle)",
                    subtitle: "Process PID \(proc.pid) is consuming heavy system resources",
                    body: "\(reasonText) • Port \(proc.port)\nClick to inspect or terminate.",
                    pid: proc.pid,
                    port: proc.port
                )
            }
        }
    }

    public func focusProcess(pid: Int32) {
        if let match = processes.first(where: { $0.pid == pid }) {
            self.selectedCategory = .all
            self.selectedProcess = match
            self.searchQuery = ""
            showStatus("Focused on PID \(pid) (\(match.displayTitle))")
        } else if trackerService.isTracking(pid: pid) {
            self.selectedCategory = .trackers
            showStatus("Opened Process Trackers for PID \(pid)")
        }
    }

    public func sendSystemNotification(title: String, subtitle: String = "", body: String, pid: Int32? = nil, port: Int? = nil) {
        // 1. UNUserNotificationCenter
        let content = UNMutableNotificationContent()
        content.title = title
        if !subtitle.isEmpty {
            content.subtitle = subtitle
        }
        content.body = body
        content.sound = .default
        if let pid = pid {
            content.userInfo["targetPID"] = pid
        }
        if let port = port {
            content.userInfo["targetPort"] = port
        }

        let request = UNNotificationRequest(identifier: "LocalCosmos_Alert_\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }

        // 2. Direct macOS system notification fallback via AppleScript (always guaranteed to display desktop banner)
        let escapedTitle = title.replacingOccurrences(of: "\"", with: "\\\"")
        let escapedSubtitle = subtitle.replacingOccurrences(of: "\"", with: "\\\"")
        let escapedBody = body.replacingOccurrences(of: "\"", with: "\\\"")

        var script = "display notification \"\(escapedBody)\" with title \"\(escapedTitle)\""
        if !subtitle.isEmpty {
            script += " subtitle \"\(escapedSubtitle)\""
        }
        script += " sound name \"Glass\""

        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script]
            try? process.run()
        }
    }

    public var filteredProcesses: [ProcessPortInfo] {
        if selectedCategory == .topConsumers {
            return computeTopConsumers()
        }

        return processes.filter { proc in
            if hideSystemProcesses && proc.isSystemDaemon { return false }
            if proc.isHidden && !showHiddenPorts { return false }
            if selectedCategory != .all && proc.category != selectedCategory { return false }
            if !searchQuery.isEmpty { return matchesSearch(proc: proc, query: searchQuery.lowercased()) }
            return true
        }
    }

    private func computeTopConsumers() -> [ProcessPortInfo] {
        let now = Date()

        // If live update is disabled and snapshot is fresh (< 20 seconds), return stable cached snapshot
        if !liveTopConsumersUpdate && !cachedTopConsumersSnapshot.isEmpty && now.timeIntervalSince(lastTopConsumersComputeTime) < 20 {
            // Keep current active processes updated in place without reordering
            let procMap = Dictionary(processes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let updated = cachedTopConsumersSnapshot.compactMap { procMap[$0.id] }
            if !updated.isEmpty {
                return updated
            }
        }

        // Rank by composite score over the rolling average window
        let candidates = processes.filter { proc in
            if hideSystemProcesses && proc.isSystemDaemon { return false }
            if proc.isHidden && !showHiddenPorts { return false }
            if !searchQuery.isEmpty { return matchesSearch(proc: proc, query: searchQuery.lowercased()) }
            return true
        }

        let ranked = candidates.sorted { a, b in
            let aScore = a.compositeScore ?? ((Double(a.memoryBytes) / (1024*1024)) + (a.cpuPercentage * 25.0))
            let bScore = b.compositeScore ?? ((Double(b.memoryBytes) / (1024*1024)) + (b.cpuPercentage * 25.0))
            return aScore > bScore
        }

        let top10 = Array(ranked.prefix(10))
        self.cachedTopConsumersSnapshot = top10
        self.lastTopConsumersComputeTime = now
        return top10
    }

    public func recalculateTopConsumersSnapshot() {
        lastTopConsumersComputeTime = .distantPast
        Task { await refresh() }
    }

    private func matchesSearch(proc: ProcessPortInfo, query: String) -> Bool {
        let matchesPort = "\(proc.port)".contains(query)
        let matchesName = proc.processName.lowercased().contains(query)
        let matchesService = proc.serviceName.lowercased().contains(query)
        let matchesPid = "\(proc.pid)".contains(query)
        let matchesCmd = proc.commandLine.lowercased().contains(query)
        return matchesPort || matchesName || matchesService || matchesPid || matchesCmd
    }

    public var groupedByCategory: [(category: ServiceCategory, items: [ProcessPortInfo])] {
        if selectedCategory == .topConsumers {
            return [(category: .topConsumers, items: filteredProcesses)]
        }

        let filtered = filteredProcesses
        var groups: [ServiceCategory: [ProcessPortInfo]] = [:]
        for item in filtered {
            groups[item.category, default: []].append(item)
        }

        return ServiceCategory.allCases.compactMap { cat in
            guard cat != .all, cat != .topConsumers, let items = groups[cat], !items.isEmpty else { return nil }
            return (category: cat, items: items)
        }
    }

    public var formattedTotalMemory: String {
        let totalMem = filteredProcesses.reduce(0) { $0 + $1.memoryBytes }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(totalMem))
    }

    // MARK: - Actions

    public func killProcess(info: ProcessPortInfo, force: Bool = false) {
        let result = ProcessControlService.shared.killProcess(pid: info.pid, force: force)
        switch result {
        case .success(let pid, let signal):
            showStatus("Terminated PID \(pid) (\(signal == .kill ? "SIGKILL" : "SIGTERM"))")
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await refresh(silent: true)
            }
        case .failure(let pid, let error):
            showStatus("Failed to kill PID \(pid): \(error)")
        }
    }

    public func killProcessTree(info: ProcessPortInfo, force: Bool = false) {
        _ = ProcessControlService.shared.killProcessTree(pid: info.pid, force: force)
        showStatus("Killed process tree for PID \(info.pid)")
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            await refresh(silent: true)
        }
    }

    public func toggleFavorite(info: ProcessPortInfo) {
        var keys = favoritePortKeys
        let key = "\(info.pid):\(info.port)"
        if keys.contains(key) {
            keys.remove(key)
        } else {
            keys.insert(key)
        }
        favoritePortKeys = keys
        Task { await refresh(silent: true) }
    }

    public func toggleHide(info: ProcessPortInfo) {
        var keys = hiddenPortKeys
        let key = "\(info.pid):\(info.port)"
        if keys.contains(key) {
            keys.remove(key)
        } else {
            keys.insert(key)
        }
        hiddenPortKeys = keys
        Task { await refresh(silent: true) }
    }

    public func copyURL(info: ProcessPortInfo) {
        if let url = info.webURL {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(url.absoluteString, forType: .string)
            showStatus("Copied \(url.absoluteString) to clipboard")
        }
    }

    public func copyPort(info: ProcessPortInfo) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("\(info.port)", forType: .string)
        showStatus("Copied port \(info.port) to clipboard")
    }

    public func copyCommandLine(info: ProcessPortInfo) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(info.commandLine, forType: .string)
        showStatus("Copied command line for PID \(info.pid)")
    }

    public func openInBrowser(info: ProcessPortInfo) {
        if let url = info.webURL {
            NSWorkspace.shared.open(url)
        }
    }

    public func searchWeb(info: ProcessPortInfo) {
        let query = "port \(info.port) \(info.serviceName) \(info.processName)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "\(info.port)"
        if let url = URL(string: "https://www.google.com/search?q=\(query)") {
            NSWorkspace.shared.open(url)
        }
    }

    public func toggleTracking(info: ProcessPortInfo) {
        if trackerService.isTracking(pid: info.pid) {
            if let session = trackerService.sessions.first(where: { $0.pid == info.pid && $0.status == .running }) {
                trackerService.stopTracking(sessionId: session.id)
                showStatus("Stopped tracking PID \(info.pid)")
            }
        } else {
            trackerService.startTracking(process: info)
            showStatus("Started performance tracking for PID \(info.pid)")
        }
    }

    private func showStatus(_ msg: String) {
        statusMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if statusMessage == msg {
                statusMessage = nil
            }
        }
    }
}
