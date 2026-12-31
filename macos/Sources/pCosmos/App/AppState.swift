import AppKit
import Combine
import SwiftUI
import UserNotifications

public enum LinkState {
    case connecting, connected, lost
}

public enum SortOrder: String, CaseIterable, Identifiable {
    case port = "Port", cpu = "CPU", memory = "Memory", name = "Name"
    public var id: String { rawValue }
}

/// Opens the sign-in sheet, for a new server or for one that needs a password or a look at its key.
public struct ConnectRequest: Identifiable {
    public let id = UUID()
    public var profile: HostProfile?
    public var error: MachineError?
}

/// A question that must be answered before anything is stopped or removed.
struct Confirmation {
    var title: String
    var text: String
    var action: String
}

@MainActor
public final class AppState: ObservableObject {
    /// The target name of this Mac. Any other target is the id of a server.
    nonisolated public static let local = "local"

    private let defaults: UserDefaults

    // MARK: Machines

    @Published public private(set) var hosts: [HostProfile] {
        didSet { defaults.set(try? JSONEncoder().encode(hosts), forKey: "pCosmos_Hosts") }
    }
    @Published public private(set) var target = AppState.local
    @Published public private(set) var links: [String: LinkState] = [:]
    @Published public var connectRequest: ConnectRequest?
    private var remotes: [String: RemoteMachine] = [:]
    /// Passwords typed in this run, so a dropped connection can be reopened. Never saved.
    private var secrets: [String: String] = [:]

    // MARK: Data of the current machine

    @Published public private(set) var processes: [ProcessPortInfo] = []
    @Published public private(set) var host: HostInfo?
    @Published public private(set) var scanError: MachineError?
    @Published public private(set) var isLoading = false
    @Published private var favoriteKeys: Set<String> = []
    @Published private var hiddenKeys: Set<String> = []
    private var busy: Set<String> = []

    // MARK: View

    @Published public var searchQuery = ""
    @Published public var selectedCategory: ServiceCategory = .all {
        didSet { if selectedCategory == .topConsumers { heldRanking = nil } }
    }
    @Published public var selectedId: String?
    @Published public var statusMessage: String?
    @Published public var statusIsError = false
    @Published public var recentHighUsageAlert: String?
    @Published public var expandedGroups: Set<String> = []
    /// The ids of the ranking while it is held in place.
    @Published public var heldRanking: [String]?

    @Published public var hideSystemProcesses: Bool { didSet { defaults.set(hideSystemProcesses, forKey: "pCosmos_HideSystemProcesses") } }
    @Published public var showHiddenPorts: Bool { didSet { defaults.set(showHiddenPorts, forKey: "pCosmos_ShowHiddenPorts") } }
    @Published public var showBackground: Bool { didSet { defaults.set(showBackground, forKey: "pCosmos_ShowBackground"); refreshSoon() } }
    @Published public var groupByApp: Bool { didSet { defaults.set(groupByApp, forKey: "pCosmos_GroupByApp") } }
    @Published public var sortOrder: SortOrder { didSet { defaults.set(sortOrder.rawValue, forKey: "pCosmos_Sort") } }
    @Published public var autoRefreshInterval: Double { didSet { defaults.set(autoRefreshInterval, forKey: "pCosmos_AutoRefreshInterval"); setupTimer() } }
    @Published public var historyWindowMinutes: Int { didSet { defaults.set(historyWindowMinutes, forKey: "pCosmos_HistoryWindowMinutes"); refreshSoon() } }
    @Published public var enableResourceAlerts: Bool { didSet { defaults.set(enableResourceAlerts, forKey: "pCosmos_EnableResourceAlerts") } }
    @Published public var cpuAlertThreshold: Double { didSet { defaults.set(cpuAlertThreshold, forKey: "pCosmos_CpuAlertThreshold") } }
    @Published public var memoryAlertThresholdMB: Double { didSet { defaults.set(memoryAlertThresholdMB, forKey: "pCosmos_MemoryAlertThresholdMB") } }

    public let trackerService: ProcessTrackerService
    private var lastNotified: [String: Date] = [:]
    private var timer: AnyCancellable?
    private var trackerUpdates: AnyCancellable?

    /// Asks before something is stopped. Tests answer for the person.
    var confirm: (Confirmation) -> Bool = AppState.ask

    public init(defaults: UserDefaults = .standard, tracker: ProcessTrackerService? = nil, autoRefresh: Bool = true) {
        self.defaults = defaults
        let tracker = tracker ?? .shared
        trackerService = tracker
        func saved<T>(_ key: String, _ fallback: T) -> T { defaults.object(forKey: "pCosmos_\(key)") as? T ?? fallback }
        hosts = defaults.data(forKey: "pCosmos_Hosts").flatMap { try? JSONDecoder().decode([HostProfile].self, from: $0) } ?? []
        hideSystemProcesses = saved("HideSystemProcesses", true)
        showHiddenPorts = saved("ShowHiddenPorts", false)
        showBackground = saved("ShowBackground", false)
        groupByApp = saved("GroupByApp", true)
        sortOrder = SortOrder(rawValue: saved("Sort", "")) ?? .port
        autoRefreshInterval = saved("AutoRefreshInterval", 3.0)
        historyWindowMinutes = saved("HistoryWindowMinutes", 60)
        enableResourceAlerts = saved("EnableResourceAlerts", true)
        cpuAlertThreshold = saved("CpuAlertThreshold", 80.0)
        memoryAlertThresholdMB = saved("MemoryAlertThresholdMB", 1500.0)
        loadKeys()
        // Views watch this object, so changes in the tracker have to pass through it.
        trackerUpdates = tracker.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        if autoRefresh {
            setupTimer()
            refreshSoon()
        }
    }

    // MARK: - Machines

    public var currentHost: HostProfile? { hosts.first { $0.id == target } }
    public var isRemote: Bool { target != Self.local }
    /// How the current machine is called in messages.
    public var machineName: String { currentHost?.title ?? "this Mac" }
    /// The machine id the tracker uses, where nil is this Mac.
    public var trackerMachine: String? { isRemote ? target : nil }
    public var isLost: Bool { isRemote && links[target] != .connected }

    private func machine(for id: String) -> Machine? { id == Self.local ? LocalMachine.shared : remotes[id] }

    public func select(_ id: String) {
        guard let profile = hosts.first(where: { $0.id == id }), links[id] != .connected else { return switchTo(id) }
        if links[id] != .connecting { Task { await reconnect(profile) } }
    }

    private func switchTo(_ id: String) {
        guard id == Self.local || hosts.contains(where: { $0.id == id }) else { return }
        target = id
        processes = []
        host = nil
        scanError = nil
        selectedId = nil
        heldRanking = nil
        recentHighUsageAlert = nil
        expandedGroups = []
        loadKeys()
        refreshSoon()
    }

    /// Connects with what is known. Opens the sheet when that is not enough.
    public func reconnect(_ profile: HostProfile) async {
        do {
            try await connect(profile, secret: nil)
        } catch {
            connectRequest = ConnectRequest(profile: profile, error: error as? MachineError ?? MachineError(.other, error.localizedDescription))
        }
    }

    /// Connects, saves the server and switches to it.
    func connect(_ draft: HostProfile, secret typed: String?) async throws {
        let profile = draft.cleaned
        let secret = typed.flatMap { $0.isEmpty ? nil : $0 } ?? secrets[profile.id]
        let before = links[profile.id]
        links[profile.id] = .connecting
        do {
            let machine = try await RemoteMachine.connect(profile, secret: secret)
            remotes[profile.id]?.close()
            remotes[profile.id] = machine
            secrets[profile.id] = secret
            if let i = hosts.firstIndex(where: { $0.id == profile.id }) { hosts[i] = profile } else { hosts.append(profile) }
            links[profile.id] = .connected
            switchTo(profile.id)
        } catch {
            // A failed try leaves an existing connection alone.
            links[profile.id] = before == .connecting ? nil : before
            if (error as? MachineError)?.kind == .auth { secrets[profile.id] = nil }
            throw error
        }
    }

    func fetchHostKey(_ profile: HostProfile) async throws -> HostKey {
        try await DispatchQueue.global(qos: .userInitiated).perform { try SSH.fetchHostKey(profile.cleaned) }
    }

    public func disconnect(_ profile: HostProfile) {
        remotes.removeValue(forKey: profile.id)?.close()
        secrets[profile.id] = nil
        links[profile.id] = nil
        if target == profile.id { switchTo(Self.local) }
    }

    public func remove(_ profile: HostProfile) {
        guard confirm(Confirmation(
            title: "Remove \(profile.title)?",
            text: "It disappears from your list, with its favorites and tracked processes. Nothing changes on the server.",
            action: "Remove"
        )) else { return }
        disconnect(profile)
        hosts.removeAll { $0.id == profile.id }
        trackerService.removeSessions(on: profile.id)
        for name in ["FavoriteKeys", "HiddenKeys"] { defaults.removeObject(forKey: "pCosmos_\(name):\(profile.id)") }
    }

    /// Ends remote sessions and tunnels with the app.
    public func closeAll() {
        remotes.values.forEach { $0.close() }
        remotes = [:]
        trackerService.saveSessions()
    }

    // MARK: - Scanning

    public func setupTimer() {
        timer?.cancel()
        guard autoRefreshInterval > 0 else { return }
        timer = Timer.publish(every: autoRefreshInterval, on: .main, in: .common).autoconnect().sink { [weak self] _ in
            Task { [weak self] in await self?.refresh() }
        }
    }

    private func refreshSoon() { Task { await refresh() } }

    public func refresh() async {
        let id = target
        guard !busy.contains(id), let machine = machine(for: id), id == Self.local || links[id] == .connected else { return }
        busy.insert(id)
        isLoading = true
        defer {
            busy.remove(id)
            isLoading = false
        }
        var options = ScanOptions()
        options.windowSeconds = TimeInterval(historyWindowMinutes * 60)
        options.includeAll = showBackground
        options.includePids = Set(trackerService.sessions(on: trackerMachine).filter { $0.status == .running }.map(\.pid))
        do {
            let result = try await machine.scan(options)
            // The person may have switched away, or reconnected, while this was running.
            guard target == id, self.machine(for: id) === machine else { return }
            host = result.host
            processes = result.processes
            scanError = nil
            updateTracking(id)
            if enableResourceAlerts { checkHighResourceUsage() }
        } catch {
            let problem = error as? MachineError ?? MachineError(.other, error.localizedDescription)
            guard self.machine(for: id) === machine else { return }
            if id != Self.local && !problem.keepsConnection {
                links[id] = .lost
                remotes.removeValue(forKey: id)?.close()
            }
            if target == id { scanError = problem }
        }
    }

    private func updateTracking(_ id: String) {
        // This Mac is sampled every second by the tracker itself.
        guard id != Self.local else { return }
        for ended in trackerService.record(processes, on: id) {
            showStatus("\(ended.processName) (PID \(ended.pid)) has exited", isError: true)
        }
        for p in processes.byProcess where p.isAutoTracked && !trackerService.sessions(on: id).contains(where: { $0.pid == p.pid && $0.startTime == p.startTime }) {
            trackerService.startTracking(process: p, on: id, isAutoTracked: true)
        }
    }

    // MARK: - Alerts

    private func checkHighResourceUsage() {
        let now = Date()
        lastNotified = lastNotified.filter { now.timeIntervalSince($0.value) < 120 }
        let limit = UInt64(memoryAlertThresholdMB * 1_048_576)
        for p in processes.byProcess where !p.isSystem && !isHidden(p) {
            let (highMemory, highCPU) = (p.memoryBytes >= limit, p.cpuPercentage >= cpuAlertThreshold)
            let key = "\(target):\(p.pid):\(p.startTime)"
            // At most one alert every two minutes for each process.
            guard highMemory || highCPU, lastNotified[key] == nil else { continue }
            lastNotified[key] = now
            let usage = [highCPU ? "\(p.formattedCPU) CPU" : nil, highMemory ? p.formattedMemory : nil].compactMap { $0 }.joined(separator: ", ")
            let place = isRemote ? " on \(machineName)" : ""
            recentHighUsageAlert = "\(p.displayTitle) (PID \(p.pid)) is using \(usage)"
            sendNotification(title: "\(p.displayTitle) is using a lot\(place)", body: "\(usage) • PID \(p.pid)\nClick to inspect or stop it.", pid: p.pid)
        }
    }

    /// Notifications need an app bundle. Asking for them from `swift run` or a test would end the app.
    static var canNotify: Bool { Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil }

    private func sendNotification(title: String, body: String, pid: Int32) {
        guard Self.canNotify else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["targetPID": pid, "target": target]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "pCosmos_\(UUID().uuidString)", content: content, trigger: nil)) { error in
            guard error != nil else { return }
            // Without permission, fall back to AppleScript. The text goes in as arguments, never as part of the script.
            _ = Shell.run("/usr/bin/osascript", [
                "-e", "on run argv", "-e", "display notification (item 2 of argv) with title (item 1 of argv) sound name \"Glass\"", "-e", "end run", title, body,
            ])
        }
    }

    public func focusProcess(pid: Int32, on machine: String = AppState.local) {
        if machine != target { select(machine) }
        selectedCategory = .all
        searchQuery = ""
        if let match = processes.first(where: { $0.pid == pid }) { selectedId = match.id }
    }

    // MARK: - Lists

    private func loadKeys() {
        func load(_ name: String) -> Set<String> {
            let saved = defaults.stringArray(forKey: keyName(name)) ?? []
            // Older versions saved "PID:port", which pointed at nothing after a restart.
            return Set(saved.compactMap { key in
                if key.hasPrefix("port:") || key.hasPrefix("app:") { return key }
                return key.split(separator: ":").last.flatMap { Int($0) }.map { "port:\($0)" }
            })
        }
        favoriteKeys = load("FavoriteKeys")
        hiddenKeys = load("HiddenKeys")
    }

    private func keyName(_ name: String) -> String { "pCosmos_\(name)" + (isRemote ? ":\(target)" : "") }

    public func isFavorite(_ p: ProcessPortInfo) -> Bool { favoriteKeys.contains(p.stableKey) }
    public func isHidden(_ p: ProcessPortInfo) -> Bool { hiddenKeys.contains(p.stableKey) }
    public func isTracking(_ p: ProcessPortInfo) -> Bool { trackerService.isTracking(p, on: trackerMachine) }
    public var hiddenCount: Int { hiddenKeys.count }
    public var selectedProcess: ProcessPortInfo? { selectedId.flatMap { id in processes.first { $0.id == id } } }

    private var visible: [ProcessPortInfo] { showHiddenPorts ? processes : processes.filter { !isHidden($0) } }
    private var base: [ProcessPortInfo] { hideSystemProcesses ? visible.filter { !$0.isSystem } : visible }

    public var filteredProcesses: [ProcessPortInfo] {
        let list: [ProcessPortInfo]
        switch selectedCategory {
        case .all, .trackers: list = base
        case .favorites: list = visible.filter(isFavorite)
        case .topConsumers: list = topConsumers
        // Picking System & OS shows it even while system processes are left out elsewhere.
        default: list = visible.filter { $0.category == selectedCategory }
        }
        let query = searchQuery.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return list }
        return list.filter { p in
            [p.isListening ? "\(p.port)" : "", "\(p.pid)", p.processName, p.projectFolderName, p.serviceName, p.commandLine, p.executablePath, p.role, p.appGroup]
                .contains { $0.lowercased().contains(query) }
        }
    }

    private var topConsumers: [ProcessPortInfo] {
        if let held = heldRanking { return held.compactMap { id in processes.first { $0.id == id } } }
        return Array(base.byProcess.sorted { $0.metrics.score > $1.metrics.score }.prefix(10))
    }

    public func holdRanking(_ hold: Bool) { heldRanking = hold ? topConsumers.map(\.id) : nil }

    public func count(_ category: ServiceCategory) -> Int {
        switch category {
        case .all: return base.count
        case .favorites: return visible.filter(isFavorite).count
        case .trackers: return trackerService.sessions(on: trackerMachine).filter { $0.status == .running }.count
        case .topConsumers: return 0
        default: return visible.filter { $0.category == category }.count
        }
    }

    public struct AppGroup: Identifiable {
        public let id: String
        public let name: String
        public let items: [ProcessPortInfo]
    }

    public struct CategorySection: Identifiable {
        public let category: ServiceCategory
        public let items: [ProcessPortInfo]
        public let groups: [AppGroup]
        public var id: String { category.id }
    }

    /// The list as shown: by category, then by app unless grouping is off.
    public var sections: [CategorySection] {
        let list = filteredProcesses
        let single = { (p: ProcessPortInfo) in AppGroup(id: p.id, name: p.displayTitle, items: [p]) }
        if selectedCategory == .topConsumers {
            return list.isEmpty ? [] : [CategorySection(category: .topConsumers, items: list, groups: list.map(single))]
        }
        let byCategory = Dictionary(grouping: sorted(list), by: \.category)
        return ServiceCategory.services.compactMap { category in
            guard let items = byCategory[category] else { return nil }
            guard groupByApp else { return CategorySection(category: category, items: items, groups: items.map(single)) }
            var order: [String] = []
            var members: [String: [ProcessPortInfo]] = [:]
            for p in items {
                if members[p.appGroup] == nil { order.append(p.appGroup) }
                members[p.appGroup, default: []].append(p)
            }
            var groups = order.map { AppGroup(id: "\(category.rawValue)/\($0)", name: $0, items: members[$0] ?? []) }
            switch sortOrder {
            case .port: break
            case .cpu: groups.sort { $0.items.totalCPU > $1.items.totalCPU }
            case .memory: groups.sort { $0.items.totalMemory > $1.items.totalMemory }
            case .name: groups.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            }
            return CategorySection(category: category, items: items, groups: groups)
        }
    }

    private func sorted(_ list: [ProcessPortInfo]) -> [ProcessPortInfo] {
        switch sortOrder {
        case .port: return list
        case .cpu: return list.sorted { $0.cpuPercentage > $1.cpuPercentage }
        case .memory: return list.sorted { $0.memoryBytes > $1.memoryBytes }
        case .name: return list.sorted { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
        }
    }

    public func recentSamples(of p: ProcessPortInfo) -> [PerformanceSample] {
        machine(for: target)?.history.samples(pid: p.pid, windowSeconds: 600) ?? []
    }

    // MARK: - Stopping

    private static func ask(_ request: Confirmation) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = request.title
        alert.informativeText = request.text
        let action = alert.addButton(withTitle: request.action)
        action.hasDestructiveAction = true
        // Return must not stop anything by accident.
        action.keyEquivalent = ""
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmStop(_ title: String, _ text: String, _ list: [ProcessPortInfo], action: String) -> Bool {
        var text = text + "\n\nOn \(machineName)\(isRemote ? " (remote)" : "")."
        if list.contains(where: \.isSystem) {
            text += isRemote
                ? "\n\nThis is part of Windows. Stopping it can crash or restart the server, or cut off your connection to it."
                : "\n\nThis is part of macOS. Stopping it can log you out or make this Mac unstable."
        }
        return confirm(Confirmation(title: title, text: text, action: action))
    }

    public func askToStop(_ p: ProcessPortInfo, mode: KillMode) {
        let text: String
        switch mode {
        case .graceful: text = "PID \(p.pid) gets a request to close and can save its work first."
            + (isRemote ? " Programs without a window usually ignore it." : "")
        case .force: text = "PID \(p.pid) ends immediately. Unsaved work in it is lost."
        case .tree: text = "PID \(p.pid) and every process it started end immediately. Unsaved work in them is lost."
        }
        let title = mode == .graceful ? "Ask \(p.displayTitle) to quit?" : "Stop \(p.displayTitle)?"
        guard confirmStop(title, text, [p], action: mode == .graceful ? "Ask to Quit" : "Stop") else { return }
        Task { await stop([p], mode: mode, label: p.displayTitle) }
    }

    public func askToStop(group: AppGroup) {
        let list = group.items.byProcess
        let text = "\(list.count) processes and everything they started end immediately. Unsaved work in them is lost."
        guard confirmStop("Stop all of \(group.name)?", text, list, action: "Stop All") else { return }
        Task { await stop(list, mode: .tree, label: group.name) }
    }

    func stop(_ list: [ProcessPortInfo], mode: KillMode, label: String) async {
        guard let machine = machine(for: target) else { return }
        var failures: [String] = []
        for p in list {
            do {
                try await machine.kill(pid: p.pid, startTime: p.startTime, mode: mode)
            } catch {
                // Stopping a parent takes its children along, so "already exited" is a success here.
                if list.count == 1 || !error.localizedDescription.contains("already exited") { failures.append(error.localizedDescription) }
            }
        }
        if let first = failures.first {
            showStatus(list.count == 1 ? first : "\(failures.count) of \(list.count) processes could not be stopped. \(first)", isError: true)
        } else {
            showStatus(mode == .graceful ? "Asked \(label) to quit" : "Stopped \(label)")
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        await refresh()
    }

    // MARK: - Other actions

    private func toggle(_ key: String, in keys: inout Set<String>, name: String) {
        if keys.remove(key) == nil { keys.insert(key) }
        defaults.set(Array(keys), forKey: keyName(name))
    }

    public func toggleFavorite(_ p: ProcessPortInfo) { toggle(p.stableKey, in: &favoriteKeys, name: "FavoriteKeys") }
    public func toggleHide(_ p: ProcessPortInfo) { toggle(p.stableKey, in: &hiddenKeys, name: "HiddenKeys") }

    public func toggleTracking(_ p: ProcessPortInfo) {
        if let session = trackerService.runningSession(of: p, on: trackerMachine) {
            trackerService.stopTracking(sessionId: session.id)
            showStatus("Stopped tracking \(p.displayTitle)")
        } else {
            trackerService.startTracking(process: p, on: trackerMachine)
            showStatus("Tracking \(p.displayTitle)")
        }
    }

    /// Tracks a process by number, also when the list leaves it out.
    public func track(pid: Int32) async -> UUID? {
        guard let machine = machine(for: target) else { return nil }
        var options = ScanOptions()
        options.windowSeconds = TimeInterval(historyWindowMinutes * 60)
        options.includeAll = showBackground
        options.includePids = Set(trackerService.sessions(on: trackerMachine).filter { $0.status == .running }.map(\.pid)).union([pid])
        do {
            guard let p = try await machine.scan(options).processes.first(where: { $0.pid == pid }) else {
                showStatus("No process with PID \(pid) on \(machineName)", isError: true)
                return nil
            }
            return trackerService.startTracking(process: p, on: trackerMachine)
        } catch {
            showStatus(error.localizedDescription, isError: true)
            return nil
        }
    }

    public func copy(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showStatus("Copied \(label)")
    }

    public func url(of p: ProcessPortInfo, host: String? = nil, port: Int? = nil) -> String {
        let host = host ?? currentHost?.host ?? "localhost"
        return "\(p.urlScheme)://\(host.contains(":") ? "[\(host)]" : host):\(port ?? p.port)"
    }

    public func openInBrowser(_ p: ProcessPortInfo) {
        Task { await openPort(p) }
    }

    /// Opens a port in the browser, for a server through a tunnel.
    func openPort(_ p: ProcessPortInfo, open: (URL) -> Void = { NSWorkspace.shared.open($0) }) async {
        var port = p.port
        if isRemote {
            guard let machine = remotes[target] else { return }
            showStatus("Opening a tunnel to port \(p.port)…")
            do {
                port = try await machine.openTunnel(to: p.port)
                showStatus("Port \(p.port) on \(machineName) is now at localhost:\(port)")
            } catch {
                return showStatus(error.localizedDescription, isError: true)
            }
        }
        if let url = URL(string: url(of: p, host: "localhost", port: port)) { open(url) }
    }

    public func revealFolder(_ path: String) {
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
    }

    public func searchWeb(_ p: ProcessPortInfo) {
        var search = URLComponents(string: "https://www.google.com/search")
        search?.queryItems = [URLQueryItem(name: "q", value: "\(p.processName) \(p.serviceName)")]
        if let url = search?.url { NSWorkspace.shared.open(url) }
    }

    func showStatus(_ text: String, isError: Bool = false) {
        statusMessage = text
        statusIsError = isError
        Task {
            try? await Task.sleep(nanoseconds: isError ? 7_000_000_000 : 3_500_000_000)
            if statusMessage == text { statusMessage = nil }
        }
    }
}
