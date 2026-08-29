import SwiftUI

public struct DashboardView: View {
    @ObservedObject var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationSplitView {
            // Sidebar with Categories & Filters
            List(selection: $appState.selectedCategory) {
                Section("Views & Categories") {
                    ForEach(ServiceCategory.allCases) { category in
                        NavigationLink(value: category) {
                            HStack {
                                Image(systemName: category.iconName)
                                    .foregroundColor(category.color)
                                    .frame(width: 20)
                                Text(category.rawValue)
                                Spacer()
                                let count = countForCategory(category)
                                if count > 0 {
                                    Text("\(count)")
                                        .font(.caption.bold())
                                        .foregroundColor(category == .topConsumers ? .red : .secondary)
                                }
                            }
                        }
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
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("LocalCosmos")
            .frame(minWidth: 220, idealWidth: 240)
        } content: {
            // Main Content: List of Processes & Ports
            VStack(spacing: 0) {
                // Branded Header & Search Bar
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        // App Icon & Title in the main bar
                        HStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [.indigo, .purple, .pink],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 32, height: 32)
                                    .shadow(color: .purple.opacity(0.3), radius: 4, x: 0, y: 2)

                                Image(systemName: "point.3.filled.connected.trianglepath")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                            }

                            VStack(alignment: .leading, spacing: 1) {
                                Text("LocalCosmos")
                                    .font(.headline)
                                    .fontWeight(.bold)
                                Text("Port & Process Inspector")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        // Search Field
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                                .font(.system(size: 11))
                            TextField("Search port, service, PID, or command...", text: $appState.searchQuery)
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
                        .padding(6)
                        .background(Color.primary.opacity(0.06))
                        .cornerRadius(8)
                        .frame(maxWidth: 280)

                        // Auto-refresh menu
                        Picker("", selection: $appState.autoRefreshInterval) {
                            Text("2s refresh").tag(2.0)
                            Text("3s refresh").tag(3.0)
                            Text("5s refresh").tag(5.0)
                            Text("10s refresh").tag(10.0)
                            Text("Manual").tag(0.0)
                        }
                        .pickerStyle(.menu)
                        .frame(width: 100)
                        .onChange(of: appState.autoRefreshInterval) { _ in
                            appState.setupTimer()
                        }

                        Button {
                            Task { await appState.refresh() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .rotationEffect(.degrees(appState.isLoading ? 360 : 0))
                                .animation(appState.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: appState.isLoading)
                        }
                        .buttonStyle(.bordered)
                        .help("Refresh now")
                    }

                    // Stability & Average Controls for Top 10 Consumers
                    if appState.selectedCategory == .topConsumers {
                        HStack(spacing: 12) {
                            HStack(spacing: 6) {
                                Image(systemName: "flame.fill")
                                    .foregroundColor(.red)
                                    .font(.caption)
                                Text("Top 10 Resource Ranking")
                                    .font(.caption.bold())
                            }

                            Spacer()

                            // Rolling Average Window Picker
                            Picker("Average Window", selection: $appState.historyWindowMinutes) {
                                Text("Last 5m").tag(5)
                                Text("Last 15m").tag(15)
                                Text("Last 30m").tag(30)
                                Text("Last 1 hour (Default)").tag(60)
                                Text("Last 2 hours").tag(120)
                            }
                            .pickerStyle(.menu)
                            .font(.caption)
                            .onChange(of: appState.historyWindowMinutes) { _ in
                                appState.recalculateTopConsumersSnapshot()
                            }

                            // Live Update Toggle Tick Box
                            Toggle(isOn: $appState.liveTopConsumersUpdate) {
                                Text("Live Updates")
                                    .font(.caption)
                            }
                            .toggleStyle(.checkbox)
                            .help("When unchecked, rankings remain stable over the rolling average window")

                            if !appState.liveTopConsumersUpdate {
                                Button {
                                    appState.recalculateTopConsumersSnapshot()
                                } label: {
                                    Label("Recalculate", systemImage: "arrow.triangle.2.circlepath")
                                        .font(.caption2)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.08))
                        .cornerRadius(8)
                    }

                    // High Resource Warning Banner if present
                    if let alert = appState.recentHighUsageAlert {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text(alert)
                                .font(.caption.weight(.medium))
                                .foregroundColor(.primary)
                            Spacer()
                            Button {
                                appState.recentHighUsageAlert = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.orange.opacity(0.12))
                        .cornerRadius(8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.02))

                Divider()

                if appState.filteredProcesses.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: appState.selectedCategory == .topConsumers ? "flame" : "network.slash")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary.opacity(0.4))
                            .padding(.top, 50)
                        Text(appState.selectedCategory == .topConsumers ? "No high consumers found" : "No active ports found")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("Try clearing your search query or changing category filters.")
                            .font(.subheadline)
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
                                .padding(.vertical, 4)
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
                            .foregroundColor(.accentColor)
                            .transition(.opacity)
                    } else {
                        Text("Total Memory: \(appState.formattedTotalMemory)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.03))
            }
            .navigationTitle(appState.selectedCategory.rawValue)
            .frame(minWidth: 420)
        } detail: {
            if let selected = appState.selectedProcess {
                ProcessDetailView(appState: appState, process: selected)
                    .frame(minWidth: 320, idealWidth: 360)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "cursorarrow.click.2")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary.opacity(0.4))
                    Text("Select a port or process to inspect details")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func countForCategory(_ category: ServiceCategory) -> Int {
        if category == .all {
            return appState.filteredProcesses.count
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
