import SwiftUI

public struct PortRowView: View {
    @ObservedObject var appState: AppState
    let process: ProcessPortInfo
    var isCompact: Bool = false
    @State private var isHovering: Bool = false

    public var body: some View {
        HStack(spacing: 10) {
            // Port badge
            HStack(spacing: 4) {
                Text("\(process.port)")
                    .font(.system(.body, design: .monospaced, weight: .bold))
                    .foregroundColor(process.category.color)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(process.category.color.opacity(0.12))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(process.category.color.opacity(0.3), lineWidth: 1)
            )

            // Service & Project Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if !process.projectFolderName.isEmpty {
                        // Project folder name prominently shown
                        Text(process.projectFolderName)
                            .font(.system(size: isCompact ? 12 : 13, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        Text("•")
                            .foregroundColor(.secondary.opacity(0.5))
                            .font(.caption2)

                        Text(process.serviceName)
                            .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                            .foregroundColor(process.category.color)
                            .lineLimit(1)
                    } else {
                        Text(process.serviceName)
                            .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        if !process.serviceDescription.isEmpty && !isCompact {
                            Text("•")
                                .foregroundColor(.secondary)
                                .font(.caption2)
                            Text(process.serviceDescription)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if appState.trackerService.isTracking(pid: process.pid) {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 6, height: 6)
                            Text("TRACKING")
                                .font(.system(size: 8, weight: .heavy))
                                .foregroundColor(Color.green)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.green.opacity(0.12))
                        .cornerRadius(3)
                    }
                }

                HStack(spacing: 6) {
                    Text("\(process.processName)")
                        .font(.system(size: isCompact ? 10 : 11, design: .monospaced))
                        .foregroundColor(.secondary)

                    Text("PID \(process.pid)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.8))

                    if let avgMem = process.avgMemoryBytes, avgMem > 0, let avgCpu = process.avgCpuPercentage {
                        Text("• Avg: \(process.formattedAvgMemory), \(String(format: "%.1f%% CPU", avgCpu))")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.orange)
                    } else {
                        if process.memoryBytes > 0 {
                            Text("• \(process.formattedMemory)")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.8))
                        }

                        if process.cpuPercentage > 0.1 {
                            Text("• \(String(format: "%.1f%% CPU", process.cpuPercentage))")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.8))
                        }
                    }
                }
            }

            Spacer()

            // Quick Actions
            HStack(spacing: 6) {
                // Open in browser
                Button {
                    appState.openInBrowser(info: process)
                } label: {
                    Image(systemName: "globe")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .padding(5)
                .background(Color.primary.opacity(isHovering ? 0.08 : 0.04))
                .cornerRadius(5)
                .help("Open http://localhost:\(process.port) in Browser")

                // Copy URL
                Button {
                    appState.copyURL(info: process)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .padding(5)
                .background(Color.primary.opacity(isHovering ? 0.08 : 0.04))
                .cornerRadius(5)
                .help("Copy URL to clipboard")

                // Kill / Inspect Menu
                Menu {
                    Button {
                        appState.toggleTracking(info: process)
                    } label: {
                        Label(
                            appState.trackerService.isTracking(pid: process.pid) ? "Stop Performance Tracking" : "Track Performance & Crashes",
                            systemImage: "waveform.path.ecg"
                        )
                    }

                    Divider()

                    Button(role: .destructive) {
                        appState.killProcess(info: process, force: false)
                    } label: {
                        Label("Terminate Process (SIGTERM)", systemImage: "xmark.circle")
                    }

                    Button(role: .destructive) {
                        appState.killProcess(info: process, force: true)
                    } label: {
                        Label("Force Kill (SIGKILL)", systemImage: "bolt.circle.fill")
                    }

                    Button(role: .destructive) {
                        appState.killProcessTree(info: process, force: true)
                    } label: {
                        Label("Kill Process Tree", systemImage: "arrow.triangle.branch")
                    }

                    Divider()

                    if !process.workingDirectory.isEmpty && process.workingDirectory != "/" {
                        Button {
                            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: process.workingDirectory)
                        } label: {
                            Label("Reveal Folder in Finder", systemImage: "folder")
                        }
                    }

                    Button {
                        appState.searchWeb(info: process)
                    } label: {
                        Label("Search Info Online", systemImage: "magnifyingglass")
                    }

                    Button {
                        appState.copyCommandLine(info: process)
                    } label: {
                        Label("Copy Command Line", systemImage: "terminal")
                    }

                    Button {
                        appState.toggleHide(info: process)
                    } label: {
                        Label(process.isHidden ? "Unhide Port" : "Hide Port", systemImage: process.isHidden ? "eye" : "eye.slash")
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.red.opacity(0.85))
                        .padding(5)
                        .background(Color.red.opacity(0.12))
                        .cornerRadius(5)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .help("Actions & process options")
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(isHovering ? Color.primary.opacity(0.04) : Color.clear)
        .cornerRadius(8)
        .contentShape(Rectangle())
        .help(process.tooltipText) // Tooltip on the entire row
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
