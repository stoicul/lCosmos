import SwiftUI

/// Switches between this Mac and saved servers.
struct HostSwitcher: View {
    @ObservedObject var appState: AppState
    @State private var isOpen = false

    var body: some View {
        let current = appState.currentHost
        let tint = current == nil ? CosmosTheme.accent : CosmosTheme.remote
        Button { isOpen.toggle() } label: {
            HStack(spacing: 9) {
                Image(systemName: current == nil ? "laptopcomputer" : "server.rack")
                    .foregroundColor(tint)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(current?.title ?? "This Mac").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(current.map { "SSH · \($0.host)" } ?? LocalMachine.computerName())
                        .font(.system(size: 10.5)).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(tint.opacity(current == nil ? 0.08 : 0.14))
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.35)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Switch between this Mac and your servers")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { menu }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 2) {
            row(icon: "laptopcomputer", tint: CosmosTheme.accent, title: "This Mac", detail: nil, state: nil, selected: !appState.isRemote) {
                appState.select(AppState.local)
            }
            ForEach(appState.hosts) { profile in
                HStack(spacing: 2) {
                    row(icon: "server.rack", tint: CosmosTheme.remote, title: profile.title,
                        detail: profile.user.isEmpty ? profile.host : "\(profile.user)@\(profile.host)",
                        state: appState.links[profile.id], selected: appState.target == profile.id) {
                        appState.select(profile.id)
                    }
                    if appState.links[profile.id] == .connected {
                        icon("eject", "Disconnect \(profile.title)") { appState.disconnect(profile) }
                    }
                    icon("pencil", "Edit \(profile.title)") { appState.connectRequest = ConnectRequest(profile: profile) }
                    icon("trash", "Remove \(profile.title) from the list") { appState.remove(profile) }
                }
            }
            Divider().padding(.vertical, 3)
            Button { close { appState.connectRequest = ConnectRequest() } } label: {
                Label("Connect to a server…", systemImage: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CosmosTheme.accent)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .frame(width: 290)
    }

    /// Closes the menu first, because a sheet can't open while it is showing.
    private func close(then action: @escaping () -> Void) {
        isOpen = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: action)
    }

    private func icon(_ name: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button { close(then: action) } label: {
            Image(systemName: name).font(.system(size: 11)).foregroundColor(.secondary).frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private func row(icon: String, tint: Color, title: String, detail: String?, state: LinkState?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button { close(then: action) } label: {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundColor(tint).frame(width: 18)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    if let detail { Text(detail).font(.system(size: 10.5)).foregroundColor(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 4)
                if let state {
                    Circle().fill(state == .connected ? Color.green : state == .connecting ? .orange : .red).frame(width: 6, height: 6)
                        .help(state == .connected ? "Connected" : state == .connecting ? "Connecting" : "Connection lost")
                }
                if selected { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundColor(tint) }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The current machine with its CPU and memory.
struct HostBar: View {
    @ObservedObject var appState: AppState

    var body: some View {
        let tint = appState.isRemote ? CosmosTheme.remote : CosmosTheme.accent
        HStack(spacing: 18) {
            if let host = appState.host {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(host.hostname).font(.system(size: 14, weight: .bold)).lineLimit(1).textSelection(.enabled)
                        Text(appState.isRemote ? "REMOTE" : "LOCAL")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(tint.opacity(0.18)).foregroundColor(tint).cornerRadius(4)
                    }
                    Text("\(host.os) · \(host.cores) cores · up \(Format.duration(host.uptimeSeconds))")
                        .font(.system(size: 11)).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                meter("CPU", host.cpu / 100, String(format: "%.0f%%", host.cpu))
                meter("Memory", host.totalMemory > 0 ? Double(host.usedMemory) / Double(host.totalMemory) : 0,
                      "\(gigabytes(host.usedMemory)) / \(gigabytes(host.totalMemory)) GB")
            } else {
                Text(appState.scanError == nil ? "Reading the processes on \(appState.machineName)…" : appState.machineName)
                    .font(.system(size: 12)).foregroundColor(.secondary)
                Spacer()
            }
        }
        .frame(minHeight: 34)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(tint.opacity(appState.isRemote ? 0.10 : 0.03))
    }

    private func gigabytes(_ bytes: UInt64) -> String { String(format: "%.0f", Double(bytes) / 1_073_741_824) }

    private func meter(_ label: String, _ share: Double, _ text: String) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(label).foregroundColor(.secondary)
                Spacer()
                Text(text).monospacedDigit()
            }
            .font(.system(size: 11))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule().fill(share >= 0.9 ? Color.red : share >= 0.7 ? .orange : CosmosTheme.accent)
                        .frame(width: geo.size.width * min(max(share, 0), 1))
                }
            }
            .frame(height: 4)
        }
        .frame(width: 130)
        .accessibilityElement(children: .combine)
    }
}
