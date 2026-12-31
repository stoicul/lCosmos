import AppKit
import Foundation
import SwiftUI
import Testing
@testable import pCosmos

private let environment = ProcessInfo.processInfo.environment

/// A profile for the test server that `Tests/remote/serve.sh` starts.
private func serverProfile(_ user: String? = nil) -> HostProfile {
    var profile = HostProfile(host: "127.0.0.1")
    profile.name = "Test server"
    profile.port = Int(environment["PCOSMOS_TEST_SSH_PORT"] ?? "")
    profile.user = user ?? NSUserName()
    profile.keyFile = environment["PCOSMOS_TEST_SSH_KEY"] ?? ""
    return profile
}

@Suite("Remote servers")
struct RemoteTests {
    @Test func agentIsTheSameAsOnWindows() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../windows/src-tauri/src/agent.ps1")
        let original = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
        #expect(AgentScript.source.trimmingCharacters(in: .newlines) == original.trimmingCharacters(in: .newlines))
        #expect(AgentScript.source.hasSuffix("}\n"))
    }

    @Test func refusesHostsThatLookLikeOptions() {
        for bad in ["", "-oProxyCommand=calc", "a b", "a;b", "$(x)"] {
            #expect(throws: MachineError.self) { try HostProfile(host: bad).validate() }
        }
        for good in ["srv01", "10.0.0.5", "srv.example.com", "fe80::1"] {
            #expect(throws: Never.self) { try HostProfile(host: good).validate() }
        }
        var profile = HostProfile(host: "srv")
        profile.user = "-x"
        #expect(throws: MachineError.self) { try profile.validate() }
    }

    @Test func explainsCommonFailures() {
        let kind = { (text: String) in SSH.explain(HostProfile(host: "srv"), text).kind }
        #expect(kind("Host key verification failed.") == .hostKey)
        #expect(kind("@ WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED! @\nHost key verification failed.") == .hostKeyChanged)
        #expect(kind("a@srv: Permission denied (publickey,password).") == .auth)
        #expect(kind("ssh: connect to host srv port 22: Connection refused") == .unreachable)
        #expect(kind("bash: powershell.exe: command not found") == .notWindows)
        #expect(kind("") == .lost)
    }

    @Test func knownHostsLinesStaySeparate() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("pcosmos-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try "old key".write(to: file, atomically: true, encoding: .utf8)
        try SSH.append("new key\n", to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "old key\nnew key\n")
    }

    @Test func reportsAServerThatDoesNotAnswer() async {
        var profile = HostProfile(host: "127.0.0.1")
        profile.port = 1
        do {
            _ = try await RemoteMachine.connect(profile, secret: nil)
            Issue.record("nothing listens there")
        } catch {
            #expect((error as? MachineError)?.kind == .unreachable)
        }
    }
}

/// Over a real SSH server. A script stands in for PowerShell, because macOS has none.
@Suite("Over SSH", .serialized, .enabled(if: environment["PCOSMOS_TEST_SSH_PORT"] != nil))
@MainActor
struct SSHTests {
    private let secret = environment["PCOSMOS_TEST_SSH_SECRET"] ?? ""

    init() {
        SSH.knownHostsOverride = environment["PCOSMOS_TEST_KNOWN_HOSTS"]
        SSH.askpassExecutable = environment["PCOSMOS_TEST_APP"] ?? ""
    }

    private func state() -> AppState {
        let defaults = UserDefaults(suiteName: "pcosmos-test-\(UUID().uuidString)")!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pcosmos-\(UUID().uuidString)")
        let state = AppState(defaults: defaults, tracker: ProcessTrackerService(storage: folder.appendingPathComponent("s.json"), defaults: defaults), autoRefresh: false)
        state.trackerService.autoTrackEnabled = false
        state.confirm = { _ in true }
        return state
    }

    private func kind(_ work: () async throws -> Void) async -> MachineError.Kind? {
        do { try await work(); return nil } catch { return (error as? MachineError)?.kind }
    }

    @Test func worksEndToEnd() async throws {
        try? FileManager.default.removeItem(atPath: SSH.knownHostsOverride!)
        let state = state()
        let profile = serverProfile()

        // First contact: refused until the key is confirmed.
        #expect(await kind { try await state.connect(profile, secret: secret) } == .hostKey)
        let key = try await state.fetchHostKey(profile)
        #expect(key.fingerprint.hasPrefix("SHA256:"))
        try SSH.trust(key)

        #expect(await kind { try await state.connect(profile, secret: "wrong") } == .auth)
        #expect(await kind { try await state.connect(serverProfile("nobody-here"), secret: secret) } == .auth)
        #expect(!state.isRemote && state.hosts.isEmpty)

        try await state.connect(profile, secret: secret)
        await state.refresh()
        #expect(state.isRemote && state.links[profile.id] == .connected)
        #expect(state.host?.hostname == "WIN-TEST" && state.scanError == nil)
        #expect(state.processes.contains { $0.serviceName == "SQL Server" && $0.port == 1433 && $0.isPublic })
        #expect(state.processes.first { $0.serviceName == "Node.js" }?.displayTitle == "sites/shop")

        // A page only the "server" serves, reached through a tunnel.
        let web = try #require(state.processes.first { $0.port == Int(environment["PCOSMOS_TEST_WEB_PORT"] ?? "") })
        var opened: URL?
        await state.openPort(web) { opened = $0 }
        let url = try #require(opened, "\(state.statusMessage ?? "")")
        #expect(url.port != web.port)
        #expect(String(decoding: try await URLSession.shared.data(from: url).0, as: UTF8.self).contains("hello from the server"))

        // Tracking and stopping.
        let victim = try #require(state.processes.first { $0.processName == "victim.exe" })
        state.toggleTracking(victim)
        await state.refresh()
        #expect(state.trackerService.sessions(on: profile.id).first?.samples.count ?? 0 > 1)
        #expect(state.trackerService.sessions(on: nil).isEmpty)
        await state.stop([victim], mode: .force, label: "victim")
        #expect(!state.processes.contains { $0.pid == victim.pid })
        #expect(state.trackerService.sessions(on: profile.id).first?.status != .running)

        // Favorites belong to one machine.
        state.toggleFavorite(web)
        #expect(state.count(.favorites) == 1)
        state.select(AppState.local)
        await state.refresh()
        #expect(!state.isFavorite(web) && !state.isRemote)
        state.select(profile.id)
        #expect(state.isFavorite(web))
        await state.refresh()

        try await takePictures(state)

        // A dropped connection is reported, and opens again without typing the password.
        let ssh = Process()
        ssh.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        ssh.arguments = ["-f", "fake-server/bin/powershell.exe"]
        try ssh.run()
        ssh.waitUntilExit()
        try await Task.sleep(nanoseconds: 500_000_000)
        await state.refresh()
        #expect(state.isLost && state.scanError?.kind == .lost && !state.processes.isEmpty)
        await state.reconnect(profile)
        await state.refresh()
        #expect(!state.isLost && state.scanError == nil && state.connectRequest == nil)

        state.disconnect(profile)
        #expect(!state.isRemote)
        #expect(await kind { try await state.connect(profile, secret: nil) } == .auth, "the password is forgotten")
        state.closeAll()
    }

    @Test(.enabled(if: environment["PCOSMOS_TEST_ACCOUNT"] != nil))
    func signsInWithAnAccountPassword() async throws {
        var profile = serverProfile(environment["PCOSMOS_TEST_ACCOUNT"])
        profile.keyFile = ""
        try SSH.trust(SSH.fetchHostKey(profile))
        let machine = try await RemoteMachine.connect(profile, secret: environment["PCOSMOS_TEST_ACCOUNT_SECRET"])
        #expect(machine.host.hostname == "WIN-TEST")
        machine.close()
    }

    /// Draws the window without showing it, to look at the layout of a build.
    private func takePictures(_ state: AppState) async throws {
        guard let folder = environment["PCOSMOS_TEST_PICTURES"] else { return }
        _ = NSApplication.shared
        NSApp.appearance = NSAppearance(named: .darkAqua)
        try await picture(DashboardView(appState: state), "\(folder)/remote.png")
        state.selectedId = state.processes.first { $0.serviceName == "SQL Server" }?.id
        try await picture(DashboardView(appState: state), "\(folder)/remote-detail.png")
        state.selectedId = nil
        try await picture(ConnectView(appState: state, request: ConnectRequest()), "\(folder)/connect.png", size: nil)
        try await picture(MenuBarPopupView(appState: state), "\(folder)/menubar.png", size: nil)
    }

    private func picture<V: View>(_ view: V, _ path: String, size: NSSize? = NSSize(width: 1240, height: 780)) async throws {
        let controller = NSHostingController(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .fullSizeContentView]
        window.setContentSize(size ?? controller.view.fittingSize)
        window.orderFrontRegardless()
        try await Task.sleep(nanoseconds: 1_500_000_000)
        let content = try #require(window.contentView)
        let bitmap = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        window.orderOut(nil)
    }
}
