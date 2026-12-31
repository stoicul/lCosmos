import SwiftUI

public struct SettingsView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var tracker = ProcessTrackerService.shared

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development build" }

    public var body: some View {
        Form {
            Section("List") {
                Picker("Refresh", selection: $appState.autoRefreshInterval) {
                    ForEach([2.0, 3, 5, 10, 30], id: \.self) { Text("Every \(Int($0)) seconds").tag($0) }
                    Text("Manually").tag(0.0)
                }
                Toggle("Hide system processes", isOn: $appState.hideSystemProcesses)
                Toggle("Show hidden items", isOn: $appState.showHiddenPorts)
            }
            Section("Alerts") {
                Toggle("Warn about heavy use", isOn: $appState.enableResourceAlerts)
                if appState.enableResourceAlerts { AlertLimits(appState: appState) }
            }
            Section("Trackers") {
                Toggle("Track processes started with PCOSMOS_TRACK=1", isOn: $tracker.autoTrackEnabled)
            }
            Section { LabeledContent("Version", value: version) }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 440)
    }
}
