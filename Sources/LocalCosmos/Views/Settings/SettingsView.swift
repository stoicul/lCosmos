import SwiftUI

public struct SettingsView: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        Form {
            Section("General Settings") {
                Picker("Auto-Refresh Interval", selection: $appState.autoRefreshInterval) {
                    Text("Every 2 seconds").tag(2.0)
                    Text("Every 3 seconds").tag(3.0)
                    Text("Every 5 seconds").tag(5.0)
                    Text("Every 10 seconds").tag(10.0)
                    Text("Every 30 seconds").tag(30.0)
                    Text("Manual refresh only").tag(0.0)
                }
                .onChange(of: appState.autoRefreshInterval) { _ in
                    appState.setupTimer()
                }

                Toggle("Hide macOS System Daemons by default", isOn: $appState.hideSystemProcesses)
                Toggle("Show Hidden / Ignored Ports", isOn: $appState.showHiddenPorts)
            }

            Section("About LocalCosmos") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0.0 (Native Swift)")
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text("Design")
                    Spacer()
                    Text("Native Menu Bar & Dashboard Process Inspector")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(20)
        .frame(width: 450, height: 250)
    }
}
