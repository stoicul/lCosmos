import SwiftUI

public struct TrackersView: View {
    @ObservedObject var trackerService: ProcessTrackerService
    @State private var selectedSessionId: UUID? = nil
    @State private var showingManualTrackSheet: Bool = false
    @State private var manualPidString: String = ""

    public init(trackerService: ProcessTrackerService) {
        self.trackerService = trackerService
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Main Sessions List Column
            VStack(spacing: 0) {
                // Header & Info Banner
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(CosmosTheme.royalBlue)

                            VStack(alignment: .leading, spacing: 1) {
                                Text("Process Trackers & Profiler")
                                    .font(.headline)
                                    .fontWeight(.bold)
                                Text("\(trackerService.activeSessionsCount) active tracking • \(trackerService.sessions.count) total history")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        Button {
                            showingManualTrackSheet = true
                        } label: {
                            Label("Track PID", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        if trackerService.sessions.contains(where: { $0.status != .running }) {
                            Button("Clear History") {
                                trackerService.clearCompletedSessions()
                                if let sel = selectedSessionId, trackerService.session(for: sel) == nil {
                                    selectedSessionId = nil
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    // Auto-Track Instruction Banner
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(CosmosTheme.royalBlue)
                            .font(.caption)
                        Text("Auto-Tracking active: Launch any script with ")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        + Text("LOCAL_COSMOS_TRACK=1 <cmd>")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(.primary)
                        + Text(" to profile automatically.")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CosmosTheme.royalBlue.opacity(0.08))
                    .cornerRadius(7)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.primary.opacity(0.02))

                Divider()

                if trackerService.sessions.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "waveform.path.ecg.rectangle")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary.opacity(0.35))
                            .padding(.top, 50)
                        Text("No Process Tracking Sessions")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("Start tracking from any process menu, or launch scripts with LOCAL_COSMOS_TRACK=1.")
                            .font(.caption)
                            .foregroundColor(.secondary.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 30)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(selection: $selectedSessionId) {
                        let active = trackerService.sessions.filter { $0.status == .running }
                        let completed = trackerService.sessions.filter { $0.status != .running }

                        if !active.isEmpty {
                            Section("Active Profiling Sessions (\(active.count))") {
                                ForEach(active) { session in
                                    TrackedSessionRowView(
                                        trackerService: trackerService,
                                        session: session,
                                        isSelected: selectedSessionId == session.id
                                    )
                                    .tag(session.id)
                                }
                            }
                        }

                        if !completed.isEmpty {
                            Section("Session History (\(completed.count))") {
                                ForEach(completed) { session in
                                    TrackedSessionRowView(
                                        trackerService: trackerService,
                                        session: session,
                                        isSelected: selectedSessionId == session.id
                                    )
                                    .tag(session.id)
                                }
                            }
                        }
                    }
                    .listStyle(.inset(alternatesRowBackgrounds: true))
                }
            }
            .frame(minWidth: 380)

            // Collapsible Detail Pane
            if let selId = selectedSessionId, let session = trackerService.session(for: selId) {
                Divider()

                TrackedSessionDetailView(trackerService: trackerService, session: session) {
                    selectedSessionId = nil
                }
                .frame(minWidth: 340, idealWidth: 380, maxWidth: 440)
                .background(Color(NSColor.windowBackgroundColor))
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectedSessionId)
        .sheet(isPresented: $showingManualTrackSheet) {
            VStack(spacing: 16) {
                Text("Track Process by PID")
                    .font(.headline)

                TextField("Enter Process ID (e.g. 12345)", text: $manualPidString)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)

                HStack(spacing: 12) {
                    Button("Cancel") {
                        showingManualTrackSheet = false
                        manualPidString = ""
                    }
                    .buttonStyle(.bordered)

                    Button("Start Tracking") {
                        if let pid = Int32(manualPidString.trimmingCharacters(in: .whitespaces)) {
                            let newId = trackerService.startTracking(pid: pid, processName: "PID \(pid)")
                            selectedSessionId = newId
                        }
                        showingManualTrackSheet = false
                        manualPidString = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(Int32(manualPidString.trimmingCharacters(in: .whitespaces)) == nil)
                }
            }
            .padding(24)
            .frame(width: 320)
        }
    }
}
