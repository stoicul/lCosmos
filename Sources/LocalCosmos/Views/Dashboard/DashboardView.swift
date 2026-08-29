import SwiftUI

public struct DashboardView: View {
    @ObservedObject var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private let mainViews: [ServiceCategory] = [.all, .trackers, .topConsumers]
    private let categoryViews: [ServiceCategory] = [.ai, .web, .backend, .database, .container, .tunnel, .system, .other]

    public var body: some View {
        NavigationSplitView {
            // Sidebar with Distinct Sections
            List(selection: $appState.selectedCategory) {
                Section("Tools & Profiling") {
                    ForEach(mainViews) { category in
                        NavigationLink(value: category) {
                            HStack(spacing: 8) {
                                Image(systemName: category.iconName)
                                    .foregroundColor(category.color)
                                    .frame(width: 18)
                                Text(category.rawValue)
                                    .font(.system(size: 13, weight: appState.selectedCategory == category ? .semibold : .regular))
                                Spacer()
                                let count = countForCategory(category)
                                if count > 0 {
                                    Text("\(count)")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(
                                            category == .topConsumers ? .red :
                                            (category == .trackers ? CosmosTheme.royalBlue : .secondary)
                                        )
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .tag(category)
                    }
                }

                Section("Service Categories") {
                    ForEach(categoryViews) { category in
                        NavigationLink(value: category) {
                            HStack(spacing: 8) {
                                Image(systemName: category.iconName)
                                    .foregroundColor(category.color)
                                    .frame(width: 18)
                                Text(category.rawValue)
                                    .font(.system(size: 13, weight: appState.selectedCategory == category ? .semibold : .regular))
                                Spacer()
                                let count = countForCategory(category)
                                if count > 0 {
                                    Text("\(count)")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .tag(category)
                    }
                }

                Section("Filters & Display") {
                    Toggle(isOn: $appState.hideSystemProcesses) {
                        Label("Hide System Daemons", systemImage: "shield.slash")
                    }
                    .toggleStyle(.switch)

                    Toggle(isOn: $appState.showHiddenPorts) {
                        Label("Show Hidden Ports", systemImage: "eye")
                    }
                    .toggleStyle(.switch)

                    Toggle(isOn: $appState.enableResourceAlerts) {
                        Label("High Usage Alerts", systemImage: "bell.badge")
                    }
                    .toggleStyle(.switch)

                    if appState.enableResourceAlerts {
                        Button {
                            let testProc = appState.processes.first
                            let targetPid = testProc?.pid ?? 37683
                            let title = testProc?.displayTitle ?? "Test Process"
                            let port = testProc?.port ?? 3000
                            appState.sendSystemNotification(
                                title: "🚨 Critical Resource Alert: \(title)",
                                subtitle: "PID \(targetPid) exceeded 80% CPU threshold",
                                body: "\(title) • 92.4% CPU, 1.6 GB Memory\nClick to inspect in LocalCosmos.",
                                pid: targetPid,
                                port: port
                            )
                        } label: {
                            Label("Test System Alert", systemImage: "bell.and.waveform")
                                .font(.caption)
                                .foregroundColor(CosmosTheme.royalBlue)
                        }
                        .buttonStyle(.borderless)
                        .padding(.vertical, 2)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("LocalCosmos")
            .frame(minWidth: 215, idealWidth: 235)
        } detail: {
            if appState.selectedCategory == .trackers {
                // Dedicated Process Trackers & Profiler View
                TrackersView(trackerService: appState.trackerService)
            } else {
                // Main Content Area with Collapsible Detail Pane
                HStack(spacing: 0) {
                    // Main List & Controls Column
                    VStack(spacing: 0) {
                        // 2-Line Header Layout
                        VStack(spacing: 10) {
                            // Line 1: Logo, Brand Title, Category Tag, and Summary Stats
                            HStack(spacing: 12) {
                                AppLogoView(size: 28)

                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text("LocalCosmos")
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundColor(.primary)

                                        Text("•")
                                            .foregroundColor(.secondary.opacity(0.4))
                                            .font(.caption)

                                        Text(appState.selectedCategory.rawValue)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(CosmosTheme.royalBlue)
                                    }

                                    Text("Port & Process Inspector")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                // Quick summary pill
                                HStack(spacing: 6) {
                                    Text("\(appState.filteredProcesses.count) ports")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.secondary)

                                    Text("•")
                                        .foregroundColor(.secondary.opacity(0.4))
                                        .font(.caption2)

                                    Text(appState.formattedTotalMemory)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.04))
                                .cornerRadius(6)
                            }

                            // Line 2: Search Bar, Auto-Refresh Picker, and Refresh Button
                            HStack(spacing: 10) {
                                // Full flexible search bar
                                HStack(spacing: 6) {
                                    Image(systemName: "magnifyingglass")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 11))
                                    TextField("Search port, service name, PID, or command...", text: $appState.searchQuery)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 11))
                                    if !appState.searchQuery.isEmpty {
                                        Button {
                                            appState.searchQuery = ""
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(.secondary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(Color.primary.opacity(0.04))
                                .cornerRadius(7)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                )

                                // Refresh Interval Picker
                                Picker("", selection: $appState.autoRefreshInterval) {
                                    Text("2s").tag(2.0)
                                    Text("3s").tag(3.0)
                                    Text("5s").tag(5.0)
                                    Text("10s").tag(10.0)
                                    Text("Manual").tag(0.0)
                                }
                                .pickerStyle(.menu)
                                .frame(width: 88)
                                .onChange(of: appState.autoRefreshInterval) { _ in
                                    appState.setupTimer()
                                }

                                // Refresh Button
                                Button {
                                    Task { await appState.refresh() }
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(CosmosTheme.royalBlue)
                                        .rotationEffect(.degrees(appState.isLoading ? 360 : 0))
                                        .animation(appState.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: appState.isLoading)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help("Refresh now")
                            }

                            // Stability & Average Controls for Top 10 Consumers (if selected)
                            if appState.selectedCategory == .topConsumers {
                                HStack(spacing: 10) {
                                    HStack(spacing: 5) {
                                        Image(systemName: "flame.fill")
                                            .foregroundColor(.red)
                                            .font(.caption2)
                                        Text("Top 10 Resource Ranking")
                                            .font(.caption2.bold())
                                    }

                                    Spacer()

                                    Picker("Window", selection: $appState.historyWindowMinutes) {
                                        Text("Last 5m").tag(5)
                                        Text("Last 15m").tag(15)
                                        Text("Last 30m").tag(30)
                                        Text("Last 1h (Default)").tag(60)
                                        Text("Last 2h").tag(120)
                                    }
                                    .pickerStyle(.menu)
                                    .font(.caption2)
                                    .controlSize(.small)
                                    .onChange(of: appState.historyWindowMinutes) { _ in
                                        appState.recalculateTopConsumersSnapshot()
                                    }

                                    Toggle(isOn: $appState.liveTopConsumersUpdate) {
                                        Text("Live Updates")
                                            .font(.caption2)
                                    }
                                    .toggleStyle(.checkbox)
                                    .controlSize(.small)

                                    if !appState.liveTopConsumersUpdate {
                                        Button("Recalculate") {
                                            appState.recalculateTopConsumersSnapshot()
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.red.opacity(0.08))
                                .cornerRadius(6)
                            }

                            // High Resource Warning Banner if present
                            if let alert = appState.recentHighUsageAlert {
                                HStack(spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(.orange)
                                        .font(.caption2)
                                    Text(alert)
                                        .font(.caption2.weight(.medium))
                                    Spacer()
                                    Button {
                                        appState.recentHighUsageAlert = nil
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.caption2)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.12))
                                .cornerRadius(6)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color.primary.opacity(0.02))

                        Divider()

                        if appState.filteredProcesses.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: appState.selectedCategory == .topConsumers ? "flame" : "network.slash")
                                    .font(.system(size: 36))
                                    .foregroundColor(.secondary.opacity(0.4))
                                    .padding(.top, 40)
                                Text(appState.selectedCategory == .topConsumers ? "No high consumers found" : "No active ports found")
                                    .font(.headline)
                                    .foregroundColor(.secondary)
                                Text("Try clearing your search query or changing category filters.")
                                    .font(.caption)
                                    .foregroundColor(.secondary.opacity(0.8))
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            List(selection: $appState.selectedProcess) {
                                ForEach(appState.groupedByCategory, id: \.category) { group in
                                    Section {
                                        ForEach(group.items) { item in
                                            PortRowView(appState: appState, process: item, isCompact: false)
                                                .tag(item)
                                        }
                                    } header: {
                                        HStack(spacing: 6) {
                                            Image(systemName: group.category.iconName)
                                                .foregroundColor(group.category.color)
                                            Text(group.category.rawValue)
                                                .font(.subheadline.bold())
                                            Spacer()
                                            Text(group.items.count == 1 ? "1 port" : "\(group.items.count) ports")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        .padding(.vertical, 2)
                                    }
                                }
                            }
                            .listStyle(.inset(alternatesRowBackgrounds: true))
                        }

                        Divider()

                        // Status Bar
                        HStack {
                            Text("\(appState.filteredProcesses.count) active listening ports")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            if let msg = appState.statusMessage {
                                Text(msg)
                                    .font(.caption.bold())
                                    .foregroundColor(CosmosTheme.royalBlue)
                                    .transition(.opacity)
                            } else {
                                Text("Total Memory: \(appState.formattedTotalMemory)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.02))
                    }
                    .frame(minWidth: 420)

                    // Collapsible Detail Inspector Pane (Appears when selected, completely disappears when closed)
                    if let selected = appState.selectedProcess {
                        Divider()

                        ProcessDetailView(appState: appState, process: selected)
                            .frame(minWidth: 320, idealWidth: 360, maxWidth: 420)
                            .background(Color(NSColor.windowBackgroundColor))
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: appState.selectedProcess)
            }
        }
    }

    private func countForCategory(_ category: ServiceCategory) -> Int {
        if category == .all {
            return appState.filteredProcesses.count
        }
        if category == .trackers {
            let active = appState.trackerService.activeSessionsCount
            return active > 0 ? active : appState.trackerService.sessions.count
        }
        if category == .topConsumers {
            let sorted = appState.processes.filter {
                if appState.hideSystemProcesses && $0.isSystemDaemon { return false }
                return true
            }
            return min(10, sorted.count)
        }
        return appState.processes.filter {
            $0.category == category && (!appState.hideSystemProcesses || !$0.isSystemDaemon)
        }.count
    }
}
