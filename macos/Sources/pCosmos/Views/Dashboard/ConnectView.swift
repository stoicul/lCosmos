import SwiftUI

/// Signs in to a Windows server over SSH.
struct ConnectView: View {
    @ObservedObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    private let isNew: Bool
    @State private var profile: HostProfile
    @State private var portText: String
    @State private var secret = ""
    @State private var isBusy = false
    @State private var error: MachineError?
    @State private var hostKey: HostKey?

    init(appState: AppState, request: ConnectRequest) {
        self.appState = appState
        isNew = request.profile == nil
        let profile = request.profile ?? HostProfile()
        _profile = State(initialValue: profile)
        _portText = State(initialValue: profile.port.map(String.init) ?? "")
        // An unknown key is not an error to show: pressing Connect brings up its fingerprint.
        _error = State(initialValue: request.error?.kind == .hostKey ? nil : request.error)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(isNew ? "Connect to a server" : "Connect to \(profile.title)").font(.headline)
                Text("Reach a Windows server through an encrypted SSH connection. Nothing is installed on it.")
                    .font(.caption).foregroundColor(.secondary)
            }

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
                field("Host") {
                    HStack {
                        TextField("server.example.com or SSH alias", text: $profile.host)
                        TextField("22", text: $portText).frame(width: 56).help("Port")
                    }
                }
                field("User") { TextField("Administrator", text: $profile.user) }
                field("Password") { SecureField("Password or key passphrase", text: $secret) }
                field("Key file") {
                    HStack {
                        TextField("Optional, such as ~/.ssh/id_ed25519", text: $profile.keyFile)
                        Button("Choose…", action: chooseKey)
                    }
                }
                field("Name") { TextField(profile.host.isEmpty ? "Optional" : profile.host, text: $profile.name) }
            }
            .textFieldStyle(.roundedBorder)
            .disabled(isBusy)

            Text("Leave the password empty to use your SSH keys or agent. It is kept in memory until you disconnect and never saved.")
                .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)

            if let hostKey {
                notice("lock.shield", .orange) {
                    Text("First connection to this server").bold()
                    Text("Check that this matches the server's key fingerprint before you trust it:")
                    Text(hostKey.fingerprint).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                }
            }
            if let error {
                notice("exclamationmark.triangle.fill", .red) { Text(error.message).textSelection(.enabled) }
            }

            DisclosureGroup("What does the server need?") {
                Text("Windows with the OpenSSH Server optional feature running. Sign in as an administrator to see and stop every process.")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 3)
            }
            .font(.caption).foregroundColor(.secondary)

            HStack {
                if isBusy { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(isBusy ? "Connecting…" : hostKey == nil ? "Connect" : "Trust and Connect") { Task { await connect() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isBusy || profile.host.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
        // A confirmed key belongs to one address only.
        .onChange(of: profile.host) { _ in reset() }
        .onChange(of: portText) { _ in reset() }
    }

    private func reset() {
        hostKey = nil
        error = nil
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        GridRow {
            Text(label).font(.system(size: 12)).foregroundColor(.secondary).gridColumnAlignment(.trailing)
            content()
        }
    }

    private func notice<Content: View>(_ icon: String, _ color: Color, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundColor(color)
            VStack(alignment: .leading, spacing: 4, content: content).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.system(size: 12))
        .padding(10)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }

    private func chooseKey() {
        let panel = NSOpenPanel()
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh")
        panel.showsHiddenFiles = true
        if panel.runModal() == .OK, let url = panel.url { profile.keyFile = url.path }
    }

    private func connect() async {
        let port = portText.trimmingCharacters(in: .whitespaces)
        // Zero is refused with a message, which is also right for text that is no number.
        profile.port = port.isEmpty ? nil : Int(port) ?? 0
        error = nil
        isBusy = true
        defer { isBusy = false }
        do {
            if let key = hostKey {
                try SSH.trust(key)
                hostKey = nil
            }
            try await appState.connect(profile, secret: secret)
            dismiss()
        } catch let problem as MachineError where problem.kind == .hostKey {
            do { hostKey = try await appState.fetchHostKey(profile) } catch { show(error) }
        } catch {
            show(error)
        }
    }

    private func show(_ problem: Error) {
        error = problem as? MachineError ?? MachineError(.other, problem.localizedDescription)
    }
}
