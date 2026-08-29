import SwiftUI

public struct TrackedSessionDetailView: View {
    @ObservedObject var trackerService: ProcessTrackerService
    let session: TrackedProcessSession
    var onClose: () -> Void

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header with Status & Close button
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(session.status.color.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: session.status.iconName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(session.status.color)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(session.projectTitle)
                                .font(.title3.bold())
                                .lineLimit(1)

                            if session.isAutoTracked {
                                Text("AUTO-TRACKED")
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(CosmosTheme.royalBlue.opacity(0.15))
                                    .foregroundColor(CosmosTheme.royalBlue)
                                    .cornerRadius(4)
                            }
                        }

                        Text("PID \(session.pid) • \(session.status.title) • Duration: \(session.formattedDuration)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if session.status == .running {
                        Button("Stop Tracking") {
                            trackerService.stopTracking(sessionId: session.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Button {
                        onClose()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Close (Esc)")
                    .keyboardShortcut(.escape, modifiers: [])
                }

                Divider()

                // Performance Timeline Chart
                VStack(alignment: .leading, spacing: 8) {
                    Label("Performance Curve Over Time", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)

                    PerformanceChartView(samples: session.samples, mode: .both, height: 170)
                }

                // Stat Cards Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    DetailCard(title: "Average CPU", value: String(format: "%.1f%%", session.avgCpu), icon: "cpu")
                    DetailCard(title: "Peak CPU", value: String(format: "%.1f%%", session.peakCpu), icon: "flame")
                    DetailCard(title: "Average Memory", value: session.formattedAvgMemory, icon: "memorychip")
                    DetailCard(title: "Peak Memory", value: session.formattedPeakMemory, icon: "gauge.medium")
                    DetailCard(title: "Started At", value: formattedTime(session.startedAt), icon: "clock")
                    DetailCard(title: "Ended At", value: session.endedAt != nil ? formattedTime(session.endedAt!) : "Active Running", icon: "clock.arrow.circlepath")
                }

                // Working Directory / Folder
                if !session.workingDirectory.isEmpty && session.workingDirectory != "/" {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label("Project Working Directory", systemImage: "folder")
                                .font(.headline)
                            Spacer()
                            Button {
                                NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: session.workingDirectory)
                            } label: {
                                Label("Reveal in Finder", systemImage: "arrow.up.forward.app")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Text(session.workingDirectory)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04))
                            .cornerRadius(8)
                    }
                }

                // Command Line Execution
                if !session.commandLine.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Execution Command Line", systemImage: "terminal")
                            .font(.headline)

                        Text(session.commandLine)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04))
                            .cornerRadius(8)
                    }
                }

                // Crash & Error Diagnostics Log Output
                if !session.errorLogs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(session.status == .running ? "System / Diagnostic Logs" : "Crash & Exit Diagnostics", systemImage: "exclamationmark.bubble")
                                .font(.headline)
                                .foregroundColor(session.status.color)
                            Spacer()
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(session.errorLogs, id: \.self) { logLine in
                                Text(logLine)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(session.status.color.opacity(0.3), lineWidth: 1)
                        )
                    }
                }
            }
            .padding(18)
        }
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .medium
        formatter.dateStyle = .none
        return formatter.string(from: date)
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
