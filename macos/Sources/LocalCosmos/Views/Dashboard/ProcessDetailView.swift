import SwiftUI

public struct ProcessDetailView: View {
    @ObservedObject var appState: AppState
    let process: ProcessPortInfo

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header with Port, App Name, and Close Button
                HStack(spacing: 12) {
                    Text("\(process.port)")
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundColor(process.category.color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(process.category.color.opacity(0.15))
                        .cornerRadius(8)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(process.displayTitle)
                            .font(.title3.bold())
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Text(process.serviceName)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            if !process.serviceDescription.isEmpty {
                                Text("•")
                                    .foregroundColor(.secondary.opacity(0.5))
                                Text(process.serviceDescription)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }

                    Spacer()

                    // Quick Browser Button
                    Button {
                        appState.openInBrowser(info: process)
                    } label: {
                        Image(systemName: "globe")
                    }
                    .buttonStyle(.bordered)
                    .help("Open in Browser")

                    // Close Panel Button
                    Button {
                        appState.selectedProcess = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Close details panel (Esc)")
                    .keyboardShortcut(.escape, modifiers: [])
                }

                Divider()

                // Key Info Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    if !process.projectFolderName.isEmpty {
                        DetailCard(title: "Project Folder", value: process.projectFolderName, icon: "folder.badge.gearshape")
                    }
                    DetailCard(title: "Process Name", value: process.processName, icon: "gearshape")
                    DetailCard(title: "PID", value: "\(process.pid)", icon: "number")
                    DetailCard(title: "Current Memory (RSS)", value: process.formattedMemory, icon: "memorychip")
                    DetailCard(title: "Current CPU", value: String(format: "%.1f%%", process.cpuPercentage), icon: "cpu")
                    DetailCard(title: "Local Address", value: "\(process.localAddress):\(process.port)", icon: "network")
                    DetailCard(title: "Protocol / IP", value: "\(process.transportProtocol) (\(process.ipVersion))", icon: "arrow.triangle.swap")
                    DetailCard(title: "Category", value: process.category.rawValue, icon: process.category.iconName)
                }

                // Working Directory (CWD) if available
                if !process.workingDirectory.isEmpty && process.workingDirectory != "/" {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label("Project Working Directory (CWD)", systemImage: "folder")
                                .font(.headline)
                            Spacer()
                            Button {
                                NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: process.workingDirectory)
                            } label: {
                                Label("Reveal in Finder", systemImage: "arrow.up.forward.app")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Text(process.workingDirectory)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04))
                            .cornerRadius(8)
                    }
                }

                // Rolling Average & Peak Consumption Section
                if let _ = process.avgMemoryBytes, let avgCpu = process.avgCpuPercentage {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Consumption Profile (\(appState.historyWindowMinutes)m Rolling Window)", systemImage: "chart.line.uptrend.xyaxis")
                            .font(.headline)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            DetailCard(title: "Average Memory", value: process.formattedAvgMemory, icon: "gauge.with.dots.needle.50percent")
                            DetailCard(title: "Average CPU", value: String(format: "%.1f%%", avgCpu), icon: "gauge.medium")
                            DetailCard(title: "Peak Memory", value: process.formattedPeakMemory, icon: "exclamationmark.triangle")
                            DetailCard(title: "Peak CPU", value: String(format: "%.1f%%", process.peakCpuPercentage ?? process.cpuPercentage), icon: "flame")
                        }
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.06))
                    .cornerRadius(10)
                }

                // Full Command Line Section
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Command Line Execution", systemImage: "terminal")
                            .font(.headline)
                        Spacer()
                        Button {
                            appState.copyCommandLine(info: process)
                        } label: {
                            Label("Copy Command", systemImage: "doc.on.doc")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                    }

                    Text(process.commandLine.isEmpty ? process.processName : process.commandLine)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.04))
                        .cornerRadius(8)
                }

                // Executable Binary Path
                if !process.executablePath.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Executable Path", systemImage: "doc.plaintext")
                            .font(.headline)
                        Text(process.executablePath)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04))
                            .cornerRadius(8)
                    }
                }

                Divider()

                // Process Actions
                VStack(alignment: .leading, spacing: 10) {
                    Text("Process Controls")
                        .font(.headline)

                    HStack(spacing: 12) {
                        Button(role: .destructive) {
                            appState.killProcess(info: process, force: false)
                        } label: {
                            Label("Graceful Stop (SIGTERM)", systemImage: "xmark.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        Button(role: .destructive) {
                            appState.killProcess(info: process, force: true)
                        } label: {
                            Label("Force Kill (SIGKILL)", systemImage: "bolt.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)

                        Button(role: .destructive) {
                            appState.killProcessTree(info: process, force: true)
                        } label: {
                            Label("Kill Tree", systemImage: "arrow.triangle.branch")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    HStack(spacing: 12) {
                        Button {
                            appState.toggleTracking(info: process)
                        } label: {
                            Label(
                                appState.trackerService.isTracking(pid: process.pid) ? "Stop Tracking" : "Track Performance & Crash Logs",
                                systemImage: "waveform.path.ecg"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(appState.trackerService.isTracking(pid: process.pid) ? .orange : CosmosTheme.royalBlue)
                    }

                    HStack(spacing: 12) {
                        Button {
                            appState.searchWeb(info: process)
                        } label: {
                            Label("Search Info Online", systemImage: "magnifyingglass")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            appState.toggleHide(info: process)
                        } label: {
                            Label(process.isHidden ? "Unhide Port" : "Hide Port", systemImage: process.isHidden ? "eye" : "eye.slash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(18)
        }
    }
}

private struct DetailCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(8)
        .background(Color.primary.opacity(0.03))
        .cornerRadius(8)
    }
}
