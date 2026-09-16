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

            Section("Resource Usage & Alerts") {
                Toggle("Enable High Resource Usage Notifications", isOn: $appState.enableResourceAlerts)

                if appState.enableResourceAlerts {
                    Picker("Memory Alert Threshold", selection: $appState.memoryAlertThresholdMB) {
                        Text("500 MB").tag(500.0)
                        Text("1.0 GB").tag(1000.0)
                        Text("1.5 GB").tag(1500.0)
                        Text("2.0 GB").tag(2000.0)
                        Text("4.0 GB").tag(4000.0)
                    }

                    Picker("CPU Alert Threshold", selection: $appState.cpuAlertThreshold) {
                        Text("50% CPU").tag(50.0)
                        Text("70% CPU").tag(70.0)
                        Text("80% CPU").tag(80.0)
                        Text("90% CPU").tag(90.0)
                    }
                }
            }

            Section("About LocalCosmos") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.2.0 (Native Swift)")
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
        .frame(width: 480, height: 320)
    }
}
