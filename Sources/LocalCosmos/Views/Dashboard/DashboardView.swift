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
                                    .frame(width: 18)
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
            .frame(minWidth: 210, idealWidth: 230)
        } content: {
            // Main Content: List of Processes & Ports
            VStack(spacing: 0) {
                // Clean Single-Line Top Bar (No text wrapping, generous layout)
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        // Brand Logo & Title on a single line
                        HStack(spacing: 8) {
                            AppLogoView(size: 24)

                            Text("LocalCosmos")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: true, vertical: false)

                            Text("•")
                                .foregroundColor(.secondary.opacity(0.5))
                                .font(.caption)

                            Text(appState.selectedCategory.rawValue)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        Spacer(minLength: 16)

                        // Flexible Search Field
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                                .font(.system(size: 11))
                            TextField("Search port, service, PID...", text: $appState.searchQuery)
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
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.04))
                        .cornerRadius(7)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .frame(minWidth: 160, maxWidth: 260)

                        // Refresh Interval Picker
                        Picker("", selection: $appState.autoRefreshInterval) {
                            Text("2s").tag(2.0)
                            Text("3s").tag(3.0)
                            Text("5s").tag(5.0)
                            Text("10s").tag(10.0)
                            Text("Manual").tag(0.0)
                        }
                        .pickerStyle(.menu)
                        .frame(width: 85)
                        .onChange(of: appState.autoRefreshInterval) { _ in
                            appState.setupTimer()
                        }

                        // Refresh Button
                        Button {
                            Task { await appState.refresh() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .rotationEffect(.degrees(appState.isLoading ? 360 : 0))
                                .animation(appState.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: appState.isLoading)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Refresh now")
                    }

                    // Stability & Average Controls for Top 10 Consumers
                    if appState.selectedCategory == .topConsumers {
                        HStack(spacing: 10) {
                            HStack(spacing: 5) {
                                Image(systemName: "flame.fill")
                                    .foregroundColor(.red)
                                    .font(.caption2)
                                Text("Top 10 Consumers")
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
                                Text("Live")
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
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.12))
                        .cornerRadius(6)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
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
                            .foregroundColor(.accentColor)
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
            .frame(minWidth: 400)
        } detail: {
            if let selected = appState.selectedProcess {
                ProcessDetailView(appState: appState, process: selected)
                    .frame(minWidth: 300, idealWidth: 340)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "cursorarrow.click.2")
                        .font(.system(size: 32))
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
