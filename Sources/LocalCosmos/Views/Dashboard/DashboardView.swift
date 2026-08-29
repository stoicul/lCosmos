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
                Section("Filters") {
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
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Options") {
                    Toggle(isOn: $appState.hideSystemProcesses) {
                        Label("Hide System Daemons", systemImage: "shield.slash")
                    }
                    .toggleStyle(.switch)

                    Toggle(isOn: $appState.showHiddenPorts) {
                        Label("Show Hidden Ports", systemImage: "eye")
                    }
                    .toggleStyle(.switch)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("Categories")
            .frame(minWidth: 200, idealWidth: 220)
        } content: {
            // Main Content: List of Processes & Ports
            VStack(spacing: 0) {
                // Search & Filter header
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Search port, process, command...", text: $appState.searchQuery)
                            .textFieldStyle(.plain)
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
                    .padding(7)
                    .background(Color.primary.opacity(0.05))
                    .cornerRadius(8)

                    Picker("Auto Refresh", selection: $appState.autoRefreshInterval) {
                        Text("Every 2s").tag(2.0)
                        Text("Every 3s").tag(3.0)
                        Text("Every 5s").tag(5.0)
                        Text("Every 10s").tag(10.0)
                        Text("Manual Only").tag(0.0)
                    }
                    .pickerStyle(.menu)
                    .frame(width: 130)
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
                .padding(12)
                .background(Color.primary.opacity(0.02))

                Divider()

                if appState.filteredProcesses.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "network.slash")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary.opacity(0.4))
                            .padding(.top, 50)
                        Text("No active ports found")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("Try disabling the 'Hide System Daemons' filter or clearing your search.")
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
            .navigationTitle("LocalCosmos Dashboard")
            .frame(minWidth: 400)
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
        return appState.processes.filter {
            $0.category == category && (!appState.hideSystemProcesses || !$0.isSystemDaemon)
        }.count
    }
}
