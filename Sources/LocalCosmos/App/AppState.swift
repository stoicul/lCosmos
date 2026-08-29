import SwiftUI
import Combine

@MainActor
public final class AppState: ObservableObject {
    @Published public var processes: [ProcessPortInfo] = []
    @Published public var isLoading: Bool = false
    @Published public var searchQuery: String = ""
    @Published public var selectedCategory: ServiceCategory = .all
    @Published public var hideSystemProcesses: Bool = false
    @Published public var showHiddenPorts: Bool = false
    @Published public var autoRefreshInterval: Double = 3.0 // seconds (0 = off)
    @Published public var selectedProcess: ProcessPortInfo?
    @Published public var statusMessage: String?
    @Published public var activePortCount: Int = 0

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
        setupTimer()
        Task {
            await refresh()
        }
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

        let mapped = scanned.map { info -> ProcessPortInfo in
            var copy = info
            copy.isHidden = hKeys.contains("\(info.pid):\(info.port)") || hKeys.contains("port:\(info.port)")
            copy.isFavorite = fKeys.contains("\(info.pid):\(info.port)") || fKeys.contains("port:\(info.port)")
            return copy
        }

        self.processes = mapped
        self.activePortCount = mapped.filter { !$0.isHidden && (!hideSystemProcesses || !$0.isSystemDaemon) }.count
        self.isLoading = false
    }

    public var filteredProcesses: [ProcessPortInfo] {
        processes.filter { proc in
            // Filter system daemons if toggled
            if hideSystemProcesses && proc.isSystemDaemon {
                return false
            }

            // Filter hidden ports unless explicitly viewing hidden
            if proc.isHidden && !showHiddenPorts {
                return false
            }

            // Category filter
            if selectedCategory != .all && proc.category != selectedCategory {
                return false
            }

            // Search query
            if !searchQuery.isEmpty {
                let query = searchQuery.lowercased()
                let matchesPort = "\(proc.port)".contains(query)
                let matchesName = proc.processName.lowercased().contains(query)
                let matchesService = proc.serviceName.lowercased().contains(query)
                let matchesPid = "\(proc.pid)".contains(query)
                let matchesCmd = proc.commandLine.lowercased().contains(query)
                return matchesPort || matchesName || matchesService || matchesPid || matchesCmd
            }

            return true
        }
    }

    public var groupedByCategory: [(category: ServiceCategory, items: [ProcessPortInfo])] {
        let filtered = filteredProcesses
        var groups: [ServiceCategory: [ProcessPortInfo]] = [:]
        for item in filtered {
            groups[item.category, default: []].append(item)
        }

        // Ordered by category enum case
        return ServiceCategory.allCases.compactMap { cat in
            guard cat != .all, let items = groups[cat], !items.isEmpty else { return nil }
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

    private func showStatus(_ msg: String) {
        statusMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if statusMessage == msg {
                statusMessage = nil
            }
        }
    }
}
