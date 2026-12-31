import SwiftUI

public struct PortRowView: View {
    @ObservedObject var appState: AppState
    let process: ProcessPortInfo
    var isCompact = false
    @State private var isHovering = false

    public var body: some View {
        let color = process.category.color
        HStack(spacing: 10) {
            Button {
                process.isListening ? appState.copy("\(process.port)", label: "port \(process.port)") : appState.copy("\(process.pid)", label: "PID \(process.pid)")
            } label: {
                Text(process.isListening ? String(process.port) : "APP")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
                    .frame(width: 52)
                    .padding(.vertical, 4)
                    .background(color.opacity(0.12))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(color.opacity(0.3)))
            }
            .buttonStyle(.plain)
            .help(process.isListening ? "Listening port. Click to copy." : "Not listening on a port. Click to copy the PID.")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(process.displayTitle)
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                        .lineLimit(1).truncationMode(.middle).layoutPriority(1)
                    tag(process.serviceName, color)
                    if !process.role.isEmpty, !isCompact { tag(process.role, .secondary) }
                    if process.isListening, process.isPublic, !isCompact {
                        tag("Network", .orange).help("Listens on a network address, so other machines may be able to connect")
                    }
                    if appState.isTracking(process) { tag("Tracking", .green) }
                    if appState.isFavorite(process) {
                        Image(systemName: "star.fill").font(.system(size: 9)).foregroundColor(.orange).accessibilityLabel("Favorite")
                    }
                }
                Text("PID \(String(process.pid))" + (process.commandLine.isEmpty ? "" : " · \(process.commandLine)"))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)

            HStack(spacing: 2) {
                if isHovering && !isCompact {
                    icon("waveform.path.ecg", appState.isTracking(process) ? "Stop tracking" : "Track") { appState.toggleTracking(process) }
                    icon(appState.isFavorite(process) ? "star.fill" : "star", appState.isFavorite(process) ? "Remove from favorites" : "Add to favorites") { appState.toggleFavorite(process) }
                }
                if process.isListening && (isHovering || isCompact) {
                    icon("globe", appState.isRemote ? "Open through a tunnel" : "Open in browser") { appState.openInBrowser(process) }
                }
                Menu { ProcessMenu(appState: appState, process: process) } label: { Image(systemName: "ellipsis") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden)
                    .frame(width: 24)
                    .help("More actions")
            }

            if !isCompact {
                Text(process.formattedCPU)
                    .foregroundColor(process.cpuPercentage >= 50 ? .red : process.cpuPercentage >= 5 ? .orange : .secondary)
                    .frame(width: 58, alignment: .trailing)
            }
            Text(process.formattedMemory).frame(width: 66, alignment: .trailing)
        }
        .font(.system(size: 11.5).monospacedDigit())
        .padding(.vertical, 3)
        .padding(.horizontal, isCompact ? 6 : 0)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .contextMenu { ProcessMenu(appState: appState, process: process) }
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 5).padding(.vertical, 1.5)
            .background(color.opacity(0.13))
            .foregroundColor(color)
            .cornerRadius(4)
    }

    private func icon(_ name: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: name).font(.system(size: 11)).frame(width: 22, height: 22).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
            .help(help)
            .accessibilityLabel(help)
    }
}

/// Everything that can be done with a process, for the row's menu and the context menu.
struct ProcessMenu: View {
    @ObservedObject var appState: AppState
    let process: ProcessPortInfo

    var body: some View {
        if process.isListening {
            Button(appState.isRemote ? "Open Through a Tunnel" : "Open in Browser") { appState.openInBrowser(process) }
            Button("Copy URL") { let url = appState.url(of: process); appState.copy(url, label: url) }
            Divider()
        }
        Button(appState.isTracking(process) ? "Stop Tracking" : "Track This Process") { appState.toggleTracking(process) }
        Button(appState.isFavorite(process) ? "Remove from Favorites" : "Add to Favorites") { appState.toggleFavorite(process) }
        Button(appState.isHidden(process) ? "Show Again" : "Hide") { appState.toggleHide(process) }
        Divider()
        Button("Copy PID") { appState.copy(String(process.pid), label: "PID \(process.pid)") }
        if !process.commandLine.isEmpty {
            Button("Copy Command Line") { appState.copy(process.commandLine, label: "the command line") }
        }
        if !process.workingDirectory.isEmpty, !appState.isRemote {
            Button("Show Folder in Finder") { appState.revealFolder(process.workingDirectory) }
        }
        Button("Search Online") { appState.searchWeb(process) }
        Divider()
        Button("Ask to Quit…") { appState.askToStop(process, mode: .graceful) }
        Button("Stop…", role: .destructive) { appState.askToStop(process, mode: .force) }
        Button("Stop with Everything It Started…", role: .destructive) { appState.askToStop(process, mode: .tree) }
    }
}

/// The processes of one app in a single row that opens on click.
struct GroupRowView: View {
    @ObservedObject var appState: AppState
    let group: AppState.AppGroup
    let category: ServiceCategory

    var body: some View {
        let isOpen = appState.expandedGroups.contains(group.id)
        let ports = Set(group.items.map(\.port)).filter { $0 > 0 }.sorted().map(String.init).joined(separator: ", ")
        let count = group.items.byProcess.count
        HStack(spacing: 10) {
            Button {
                if isOpen { appState.expandedGroups.remove(group.id) } else { appState.expandedGroups.insert(group.id) }
            } label: {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: isOpen ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                        Image(systemName: "square.stack.3d.up").foregroundColor(category.color)
                    }
                    .frame(width: 52)
                    Text(group.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(count == 1 ? "1 process" : "\(count) processes").foregroundColor(.secondary)
                    if !ports.isEmpty { Text("ports \(ports)").foregroundColor(.secondary).lineLimit(1).help(ports) }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(isOpen ? "Collapse" : "Expand") \(group.name)")
            Text(Format.percent(group.items.totalCPU)).foregroundColor(.secondary).frame(width: 58, alignment: .trailing)
            Text(Format.bytes(group.items.totalMemory)).frame(width: 66, alignment: .trailing)
        }
        .font(.system(size: 11.5).monospacedDigit())
        .padding(.vertical, 5)
        .contextMenu { Button("Stop All of \(group.name)…", role: .destructive) { appState.askToStop(group: group) } }
    }
}
