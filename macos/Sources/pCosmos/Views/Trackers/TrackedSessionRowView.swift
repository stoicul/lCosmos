import SwiftUI

public struct TrackedSessionRowView: View {
    @ObservedObject var trackerService: ProcessTrackerService
    let session: TrackedProcessSession
    var isSelected: Bool = false
    @State private var isHovering: Bool = false

    public var body: some View {
        HStack(spacing: 12) {
            // Status Icon / Pulse
            ZStack {
                Circle()
                    .fill(session.status.color.opacity(0.15))
                    .frame(width: 30, height: 30)

                Image(systemName: session.status.iconName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(session.status.color)
            }

            // Session Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.projectTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    if session.isAutoTracked {
                        Text("AUTO")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(CosmosTheme.royalBlue.opacity(0.12))
                            .foregroundColor(CosmosTheme.royalBlue)
                            .cornerRadius(3)
                    }

                    Spacer()

                    Text(session.status.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(session.status.color)
                }

                HStack(spacing: 6) {
                    Text("\(session.processName)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)

                    Text("PID \(session.pid)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.8))

                    Text("• Duration: \(session.formattedDuration)")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.8))

                    if session.status == .running {
                        Text("• \(String(format: "%.1f%% CPU", session.currentCpu)), \(session.formattedCurrentMemory)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(CosmosTheme.royalBlue)
                    } else {
                        Text("• Peak: \(String(format: "%.1f%% CPU", session.peakCpu)), \(session.formattedPeakMemory)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.8))
                    }
                }
            }

            Spacer()

            // Actions Menu
            Menu {
                if session.status == .running {
                    Button(role: .destructive) {
                        trackerService.stopTracking(sessionId: session.id)
                    } label: {
                        Label("Stop Tracking", systemImage: "stop.circle")
                    }
                }

                Button(role: .destructive) {
                    trackerService.removeSession(id: session.id)
                } label: {
                    Label("Remove Session Log", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .padding(6)
                    .background(Color.primary.opacity(isHovering ? 0.08 : 0.03))
                    .cornerRadius(5)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? CosmosTheme.royalBlue.opacity(0.1) : (isHovering ? Color.primary.opacity(0.04) : Color.clear))
        .cornerRadius(8)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
