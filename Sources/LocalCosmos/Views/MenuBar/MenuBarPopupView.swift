import SwiftUI

public struct MenuBarPopupView: View {
    @ObservedObject var appState: AppState
    var openDashboardAction: (() -> Void)?

    public var body: some View {
        VStack(spacing: 0) {
            // Header with floating transparent Neon Atomic Logo and title
            HStack(spacing: 8) {
                AppLogoView(size: 24)

                Text("LocalCosmos")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [CosmosTheme.neonCyan, CosmosTheme.electricViolet],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                Spacer()

                if let status = appState.statusMessage {
                    Text(status)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .transition(.opacity)
                }

                Button {
                    Task { await appState.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(CosmosTheme.neonCyan)
                        .rotationEffect(.degrees(appState.isLoading ? 360 : 0))
                        .animation(appState.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: appState.isLoading)
                }
                .buttonStyle(.plain)
                .help("Refresh Ports")
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Search Bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(CosmosTheme.neonCyan.opacity(0.8))
                    .font(.system(size: 11))
                TextField("Filter by port, app, or PID...", text: $appState.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                if !appState.searchQuery.isEmpty {
                    Button {
                        appState.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.05))
            .cornerRadius(7)
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(CosmosTheme.neonCyan.opacity(0.15), lineWidth: 1)
            )
            .padding(.horizontal, 10)
            .padding(.bottom, 6)

            // Category Filter Pills
            CategoryFilterBar(appState: appState)
                .padding(.bottom, 4)

            Divider()

            // List of Ports Grouped by Category
            ScrollView {
                if appState.filteredProcesses.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "network.slash")
                            .font(.system(size: 28))
                            .foregroundColor(.secondary.opacity(0.5))
                            .padding(.top, 24)
                        Text(appState.searchQuery.isEmpty ? "No active listening ports found" : "No matches for \"\(appState.searchQuery)\"")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 24)
                } else {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(appState.groupedByCategory, id: \.category) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                // Category Header
                                HStack(spacing: 5) {
                                    Image(systemName: group.category.iconName)
                                        .font(.system(size: 10))
                                        .foregroundColor(group.category.color)
                                    Text(group.category.rawValue.uppercased())
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Text("\(group.items.count)")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.secondary.opacity(0.8))
                                }
                                .padding(.horizontal, 8)
                                .padding(.top, 4)

                                // Rows
                                ForEach(group.items) { item in
                                    PortRowView(appState: appState, process: item, isCompact: true)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
            }
            .frame(maxHeight: 380)

            Divider()

            // Bottom Footer
            HStack(spacing: 12) {
                Toggle(isOn: $appState.hideSystemProcesses) {
                    Text("Hide System")
                        .font(.system(size: 11))
                }
                .toggleStyle(.checkbox)

                Spacer()

                if let openDash = openDashboardAction {
                    Button("Dashboard") {
                        openDash()
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundColor(CosmosTheme.neonCyan)
                }

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .font(.system(size: 11))
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.03))
        }
        .frame(width: 395)
    }
}
