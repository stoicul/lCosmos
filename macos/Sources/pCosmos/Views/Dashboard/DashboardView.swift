import SwiftUI

public struct DashboardView: View {
    @ObservedObject var appState: AppState
    @FocusState private var searchFocused: Bool

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationSplitView {
            SidebarView(appState: appState)
                .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 320)
        } detail: {
            VStack(spacing: 0) {
                HostBar(appState: appState)
                Divider()
                banners
                HStack(spacing: 0) {
                    if appState.selectedCategory == .trackers {
                        TrackersView(appState: appState, trackerService: appState.trackerService)
                            .id(appState.target)
                    } else {
                        VStack(spacing: 0) {
                            toolbar
                            Divider()
                            list
                            Divider()
                            footer
                        }
                        .frame(minWidth: 420)
                        if let selected = appState.selectedProcess {
                            Divider()
                            ProcessDetailView(appState: appState, process: selected)
                                .frame(minWidth: 320, idealWidth: 360, maxWidth: 420)
                                .background(Color(NSColor.windowBackgroundColor))
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: appState.selectedProcess?.id)
            }
        }
        .sheet(item: $appState.connectRequest) { ConnectView(appState: appState, request: $0) }
        .background {
            // Shortcuts without a visible button.
            Group {
                Button("") { searchFocused = true }.keyboardShortcut("f")
                Button("") { Task { await appState.refresh() } }.keyboardShortcut("r")
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Header

    @ViewBuilder private var banners: some View {
        if appState.isRemote, appState.host?.elevated == false {
            Text("Signed in without administrator rights, so some command lines are missing and other users' processes can't be stopped.")
                .font(.system(size: 11)).foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 5)
            Divider()
        }
        if let error = appState.scanError {
            banner("bolt.horizontal.circle.fill", .red, error.message + (appState.isLost && appState.host != nil ? " The list below is the last one received." : "")) {
                if appState.isLost, let profile = appState.currentHost {
                    let connecting = appState.links[profile.id] == .connecting
                    Button(connecting ? "Reconnecting…" : "Reconnect") { Task { await appState.reconnect(profile) } }.disabled(connecting)
                    Button("Back to This Mac") { appState.select(AppState.local) }
                }
            }
        } else if let alert = appState.recentHighUsageAlert {
            banner("exclamationmark.triangle.fill", .orange, alert) {
                Button { appState.recentHighUsageAlert = nil } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain).help("Dismiss").accessibilityLabel("Dismiss warning")
            }
        }
    }

    private func banner<Content: View>(_ icon: String, _ color: Color, _ text: String, @ViewBuilder actions: () -> Content) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundColor(color)
                Text(text).textSelection(.enabled)
                Spacer()
                actions().controlSize(.small)
            }
            .font(.system(size: 12))
            .padding(.horizontal, 16).padding(.vertical, 7)
            .background(color.opacity(0.12))
            Divider()
        }
    }

    private var toolbar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search by port, name, PID or command (⌘F)", text: $appState.searchQuery)
                        .textFieldStyle(.plain)
                        .focused($searchFocused)
                    if !appState.searchQuery.isEmpty {
                        Button { appState.searchQuery = "" } label: { Image(systemName: "xmark.circle.fill").foregroundColor(.secondary) }
                            .buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }
                .font(.system(size: 12))
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(Color.primary.opacity(0.04))
                .cornerRadius(7)
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(0.1)))

                if appState.selectedCategory != .topConsumers {
                    Picker("Sort", selection: $appState.sortOrder) {
                        ForEach(SortOrder.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .fixedSize()
                }
                Picker("Refresh", selection: $appState.autoRefreshInterval) {
                    ForEach([2.0, 3, 5, 10, 30], id: \.self) { Text("every \(Int($0))s").tag($0) }
                    Text("manually").tag(0.0)
                }
                .fixedSize()
                Button { Task { await appState.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                    .disabled(appState.isLost)
                    .help("Refresh now (⌘R)").accessibilityLabel("Refresh now")
            }
            if appState.selectedCategory == .topConsumers {
                HStack(spacing: 14) {
                    Text("Ranked by average and peak CPU and memory.").foregroundColor(.secondary)
                    Spacer()
                    Picker("Over the last", selection: $appState.historyWindowMinutes) {
                        Text("5 minutes").tag(5)
                        Text("15 minutes").tag(15)
                        Text("30 minutes").tag(30)
                        Text("hour").tag(60)
                        Text("2 hours").tag(120)
                    }
                    .fixedSize()
                    Toggle("Hold this ranking", isOn: Binding(get: { appState.heldRanking != nil }, set: appState.holdRanking))
                }
            }
        }
        .font(.system(size: 12))
        .controlSize(.small)
        .padding(.horizontal, 16).padding(.vertical, 9)
    }

    // MARK: - List

    @ViewBuilder private var list: some View {
        let sections = appState.sections
        if sections.isEmpty {
            empty
        } else {
            List(selection: $appState.selectedId) {
                ForEach(sections) { section in
                    Section {
                        ForEach(rows(of: section)) { row in
                            switch row.content {
                            case .group(let group):
                                GroupRowView(appState: appState, group: group, category: section.category)
                            case .process(let process, let indented):
                                HStack(spacing: 8) {
                                    if let rank = row.rank {
                                        Text("\(rank)").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundColor(.red).frame(width: 20)
                                    }
                                    PortRowView(appState: appState, process: process)
                                }
                                .padding(.leading, indented ? 22 : 0)
                            }
                        }
                    } header: {
                        HStack(spacing: 6) {
                            Image(systemName: section.category.iconName).foregroundColor(section.category.color)
                            Text(section.category.rawValue).font(.subheadline.bold())
                            Text("\(section.items.count)").font(.caption).foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .listStyle(.inset)
        }
    }

    private struct Row: Identifiable {
        enum Content {
            case group(AppState.AppGroup)
            case process(ProcessPortInfo, indented: Bool)
        }
        let id: String
        let content: Content
        var rank: Int?
    }

    private func rows(of section: AppState.CategorySection) -> [Row] {
        if section.category == .topConsumers {
            return section.items.enumerated().map { Row(id: $1.id, content: .process($1, indented: false), rank: $0 + 1) }
        }
        return section.groups.flatMap { group -> [Row] in
            guard group.items.count > 1 else { return group.items.map { Row(id: $0.id, content: .process($0, indented: false)) } }
            let children = appState.expandedGroups.contains(group.id) ? group.items.map { Row(id: $0.id, content: .process($0, indented: true)) } : []
            return [Row(id: group.id, content: .group(group))] + children
        }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            AppLogoView(size: 52)
            if appState.host == nil {
                Text(appState.scanError == nil ? "Reading the processes on \(appState.machineName)…" : "Nothing to show yet")
            } else if !appState.searchQuery.isEmpty {
                Text("Nothing matches “\(appState.searchQuery)”")
                Button("Clear Search") { appState.searchQuery = "" }
            } else if appState.selectedCategory == .favorites {
                Text("No favorites on this machine")
                Text("Use the star on any row to keep it here.").font(.caption)
            } else {
                Text("Nothing in this category")
            }
        }
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        let shown = appState.filteredProcesses
        return HStack {
            Text("\(shown.byProcess.count) processes, \(shown.filter(\.isListening).count) listening ports")
            Spacer()
            if let message = appState.statusMessage {
                Text(message).bold().foregroundColor(appState.statusIsError ? .red : CosmosTheme.accent).lineLimit(1).help(message)
            } else {
                Text("\(Format.bytes(shown.totalMemory)) in use by these")
            }
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .padding(.horizontal, 16).padding(.vertical, 6)
    }
}

struct SidebarView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                AppLogoView(size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text("pCosmos").font(.system(size: 15, weight: .bold, design: .rounded))
                    Text("Processes Cosmos").font(.system(size: 10.5)).foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 10)
            HostSwitcher(appState: appState).padding(.horizontal, 10).padding(.bottom, 6)

            List(selection: Binding(get: { appState.selectedCategory }, set: { appState.selectedCategory = $0 ?? .all })) {
                Section { ForEach(ServiceCategory.views) { item($0) } }
                Section("Categories") {
                    ForEach(ServiceCategory.services.filter { appState.count($0) > 0 || $0 == appState.selectedCategory }) { item($0) }
                }
                Section("Show") {
                    Toggle("Group by app", isOn: $appState.groupByApp).help("Collect the processes of one app into a single row")
                    Toggle("Background processes", isOn: $appState.showBackground).help("Also list processes that use no network and match no known app")
                    Toggle("System processes", isOn: Binding(get: { !appState.hideSystemProcesses }, set: { appState.hideSystemProcesses = !$0 }))
                    Toggle("Hidden items (\(appState.hiddenCount))", isOn: $appState.showHiddenPorts)
                }
                Section("Alerts") {
                    Toggle("Warn about heavy use", isOn: $appState.enableResourceAlerts)
                    if appState.enableResourceAlerts { AlertLimits(appState: appState).labelsHidden() }
                }
            }
            .listStyle(.sidebar)
            .toggleStyle(.checkbox)
            .font(.system(size: 12))
        }
    }

    private func item(_ category: ServiceCategory) -> some View {
        HStack(spacing: 8) {
            Image(systemName: category.iconName).foregroundColor(category.color).frame(width: 18)
            Text(category.rawValue).font(.system(size: 13)).lineLimit(1)
            Spacer()
            let count = appState.count(category)
            if count > 0 { Text("\(count)").font(.system(size: 11, design: .rounded)).foregroundColor(.secondary) }
        }
        .tag(category)
    }
}

/// When to warn. CPU counts one busy core as 100%, like Activity Monitor.
struct AlertLimits: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Picker("CPU limit", selection: $appState.cpuAlertThreshold) {
            ForEach([50.0, 70, 80, 90, 200, 400], id: \.self) { Text("\(Int($0))% CPU").tag($0) }
        }
        .help("100% is one busy core, like in Activity Monitor")
        Picker("Memory limit", selection: $appState.memoryAlertThresholdMB) {
            Text("500 MB").tag(500.0)
            Text("1 GB").tag(1000.0)
            Text("1.5 GB").tag(1500.0)
            Text("2 GB").tag(2000.0)
            Text("4 GB").tag(4000.0)
            Text("8 GB").tag(8000.0)
        }
    }
}
