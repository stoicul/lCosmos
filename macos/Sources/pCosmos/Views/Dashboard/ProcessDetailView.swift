import SwiftUI

public struct ProcessDetailView: View {
    @ObservedObject var appState: AppState
    let process: ProcessPortInfo

    public var body: some View {
        let color = process.category.color
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Text(process.isListening ? ":\(String(process.port))" : "APP")
                        .font(.system(size: process.isListening ? 20 : 14, weight: .bold, design: .monospaced))
                        .foregroundColor(color)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(color.opacity(0.15))
                        .cornerRadius(8)
                    Spacer()
                    if process.isListening {
                        Button { appState.openInBrowser(process) } label: { Image(systemName: "globe") }
                            .help(appState.isRemote ? "Open through a tunnel" : "Open in browser")
                    }
                    Button { appState.selectedId = nil } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Close (Esc)").accessibilityLabel("Close details")
                    .keyboardShortcut(.escape, modifiers: [])
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(process.displayTitle).font(.title3.bold()).textSelection(.enabled)
                    Text(process.serviceName).font(.subheadline.bold()).foregroundColor(color)
                    Text([process.serviceDescription, process.role].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption).foregroundColor(.secondary)
                }

                let isTracked = appState.isTracking(process)
                Button { appState.toggleTracking(process) } label: {
                    Label(isTracked ? "Stop Tracking" : "Track This Process", systemImage: "waveform.path.ecg").frame(maxWidth: .infinity)
                }
                .tint(isTracked ? .orange : CosmosTheme.accent)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    DetailCard(title: "PID", value: String(process.pid), icon: "number")
                    DetailCard(title: "Started by PID", value: String(process.parentPid), icon: "arrow.turn.down.right")
                    DetailCard(title: "Process", value: process.processName, icon: "gearshape")
                    if !process.user.isEmpty { DetailCard(title: "User", value: process.user, icon: "person") }
                    DetailCard(title: "CPU (100% = one core)", value: process.formattedCPU, icon: "cpu")
                    DetailCard(title: "Memory", value: process.formattedMemory, icon: "memorychip")
                    if process.startTime > 0 {
                        DetailCard(title: "Started", value: Date(timeIntervalSince1970: TimeInterval(process.startTime)).formatted(date: .abbreviated, time: .shortened), icon: "clock")
                    }
                    if process.isListening {
                        DetailCard(title: process.isPublic ? "Reachable from" : "Reachable only from",
                                   value: process.isPublic ? "the network" : (appState.isRemote ? "the server" : "this Mac"), icon: "network")
                    }
                }

                let samples = appState.recentSamples(of: process)
                if samples.count > 1 {
                    PerformanceChartView(samples: samples, height: 130)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(appState.historyWindowMinutes < 60 ? "Last \(appState.historyWindowMinutes) minutes" : appState.historyWindowMinutes == 60 ? "Last hour" : "Last 2 hours").font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        DetailCard(title: "Average CPU", value: Format.percent(process.metrics.avgCPU), icon: "gauge.medium")
                        DetailCard(title: "Peak CPU", value: Format.percent(process.metrics.peakCPU), icon: "flame")
                        DetailCard(title: "Average memory", value: Format.bytes(process.metrics.avgMemory), icon: "gauge.medium")
                        DetailCard(title: "Peak memory", value: Format.bytes(process.metrics.peakMemory), icon: "flame")
                    }
                }

                if !process.workingDirectory.isEmpty {
                    code("Working folder", process.workingDirectory) {
                        if !appState.isRemote { Button("Show in Finder") { appState.revealFolder(process.workingDirectory) } }
                    }
                }
                if !process.commandLine.isEmpty {
                    code("Command line", process.commandLine) {
                        Button("Copy") { appState.copy(process.commandLine, label: "the command line") }
                    }
                }
                if !process.executablePath.isEmpty {
                    code("Program", process.executablePath) {
                        Button("Copy") { appState.copy(process.executablePath, label: "the path") }
                    }
                }

                Divider()

                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        action("Ask to Quit…", "xmark.circle") { appState.askToStop(process, mode: .graceful) }
                        action("Stop…", "bolt.circle.fill") { appState.askToStop(process, mode: .force) }.tint(.red)
                    }
                    action("Stop with Everything It Started…", "arrow.triangle.branch") { appState.askToStop(process, mode: .tree) }.tint(.red)
                    HStack(spacing: 8) {
                        action("Search Online", "magnifyingglass") { appState.searchWeb(process) }
                        action(appState.isHidden(process) ? "Show Again" : "Hide", appState.isHidden(process) ? "eye" : "eye.slash") { appState.toggleHide(process) }
                    }
                }
            }
            .buttonStyle(.bordered)
            .padding(18)
        }
    }

    private func action(_ title: String, _ icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) { Label(title, systemImage: icon).frame(maxWidth: .infinity) }
    }

    private func code<Actions: View>(_ title: String, _ text: String, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                actions().controlSize(.small)
            }
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.04))
                .cornerRadius(8)
        }
    }
}

private struct DetailCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundColor(.secondary).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                Text(value).font(.system(size: 12, weight: .semibold)).lineLimit(1).textSelection(.enabled).help(value)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Color.primary.opacity(0.03))
        .cornerRadius(8)
    }
}
