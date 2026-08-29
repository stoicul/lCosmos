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
                            HStack(spacing: 8) {
                                Image(systemName: category.iconName)
                                    .foregroundColor(category.color)
                                    .frame(width: 20)
                                Text(category.rawValue)
                                    .font(.system(size: 13, weight: appState.selectedCategory == category ? .semibold : .regular))
                                Spacer()
                                let count = countForCategory(category)
                                if count > 0 {
                                    Text("\(count)")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(category == .topConsumers ? .red : .secondary)
                                }
                            }
                            .padding(.vertical, 2)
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
            .frame(minWidth: 230, idealWidth: 250)
        } content: {
            // Main Content: List of Processes & Ports
            VStack(spacing: 0) {
                // Branded Header & Search Bar
                VStack(spacing: 10) {
                    HStack(spacing: 14) {
                        // Floating Transparent Minimalist Orbit Socket Logo (Option C)
                        HStack(spacing: 10) {
                            AppLogoView(size: 34)

                            VStack(alignment: .leading, spacing: 1) {
                                Text("LocalCosmos")
                                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [CosmosTheme.mintTeal, CosmosTheme.sapphireBlue],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                Text("Port & Process Inspector")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        // Mint/Sapphire accented Search Field
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(CosmosTheme.mintTeal.opacity(0.85))
                                .font(.system(size: 12))
                            TextField("Search port, service, PID, or command...", text: $appState.searchQuery)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12))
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
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.05))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(CosmosTheme.mintTeal.opacity(0.25), lineWidth: 1)
                        )
                        .frame(maxWidth: 300)

                        // Auto-refresh menu
                        Picker("", selection: $appState.autoRefreshInterval) {
                            Text("2s refresh").tag(2.0)
                            Text("3s refresh").tag(3.0)
                            Text("5s refresh").tag(5.0)
                            Text("10s refresh").tag(10.0)
                            Text("Manual").tag(0.0)
                        }
                        .pickerStyle(.menu)
                        .frame(width: 105)
                        .onChange(of: appState.autoRefreshInterval) { _ in
                            appState.setupTimer()
                        }

                        Button {
                            Task { await appState.refresh() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(CosmosTheme.mintTeal)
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
                .padding(14)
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
                            .foregroundColor(CosmosTheme.mintTeal)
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
