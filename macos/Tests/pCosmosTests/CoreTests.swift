import Foundation
import Testing
@testable import pCosmos

private func service(_ name: String, _ command: String = "", _ executable: String = "") -> String? {
    Classifier.matchByName(name: name, command: command, executable: executable)?.name
}

@Suite("Names and categories")
struct ClassifierTests {
    @Test func matchesWholeWordsOnly() {
        #expect(Classifier.hasWord("node_modules/vite/bin/vite.js", "vite"))
        #expect(!Classifier.hasWord("invite-service", "vite"))
        #expect(!Classifier.hasWord("préviter", "vite"))
    }

    @Test func namesDevelopmentServers() {
        #expect(service("node", "next-server") == "Next.js")
        #expect(service("node", "node /app/node_modules/.bin/vite") == "Vite")
        #expect(service("postgres", "postgres -D /data") == "PostgreSQL")
        #expect(service("Python", "uvicorn app:main --port 8000") == "Uvicorn")
        #expect(service("redis-server", "redis-server *:6379") == "Redis")
        #expect(service("w3wp.exe") == "IIS Worker")
    }

    @Test func doesNotMislabelLookalikes() {
        #expect(service("mongo-express-gopher") != "Go")
        #expect(service("operator") == nil)
        #expect(service("GameInputRedistService.exe") == nil)
        #expect(service("films", "/Users/a/films --all") == nil)
    }

    @Test func groupsAppsByBundle() {
        let helper = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper"
        #expect(Classifier.appBundleName(helper) == "Google Chrome")
        #expect(service("Google Chrome Helper", helper, helper) == "Google Chrome")
        #expect(Classifier.matchByName(name: "rapportd", command: "", executable: "/usr/libexec/rapportd")?.category == .system)
        #expect(Classifier.matchByName(name: "Safari", command: "", executable: "/System/Cryptexes/App/System/Applications/Safari.app/Contents/MacOS/Safari")?.category == .browser)
    }

    @Test func findsProjects() {
        #expect(Classifier.projectFolder("/Users/me/Developer/shop/apps/web", home: "/Users/me") == "shop/apps/web")
        #expect(Classifier.projectFolder("/Users/me", home: "/Users/me") == "")
        #expect(Classifier.projectFolder("/", home: "/Users/me") == "")
        #expect(Classifier.projectFolder("/Applications/Thing.app/Contents") == "")
        #expect(Classifier.scriptFolder(#""C:\Program Files\nodejs\node.exe" "D:\apps\shop\server.js" --port 1"#) == #"D:\apps\shop"#)
        #expect(Classifier.scriptFolder(#"C:\fnm\node.exe backend/dist/src/main.js"#) == "")
        #expect(Classifier.projectFolder(#"D:\apps\shop"#) == "apps/shop")
        #expect(Classifier.role(name: "w3wp.exe", command: #"w3wp.exe -ap "Shop" -v "v4.0""#) == "App pool: Shop")
        #expect(Classifier.role(name: "node", command: "node /srv/shop/server.js") == "server.js")
    }
}

@Suite("Reading and listing")
struct ListTests {
    private func process(_ pid: Int32, _ name: String) -> RawProcess {
        var p = RawProcess(pid: pid, name: name)
        (p.startTime, p.memory) = (1, 1 << 20)
        return p
    }

    @Test func cpuCountsOneCoreAsHundred() {
        var meter = CpuMeter()
        var list = [process(1, "a")]
        list[0].cpuTime = 500
        #expect(meter.measure(ticks: 1000, idle: 100, cores: 4, processes: &list) == 0) // nothing to compare with yet
        #expect(list[0].cpu == 0)
        list[0].cpuTime = 1500 // one of four cores, for the whole time
        #expect(meter.measure(ticks: 2000, idle: 3100, cores: 4, processes: &list) == 25)
        #expect(list[0].cpu == 100)
    }

    @Test func readsPsAndLsof() {
        #expect(LocalMachine.parseTime("12:34.50") == 7_545_000_000)
        #expect(LocalMachine.parseTime("1:00:00.01") == 36_000_100_000)
        let fields = LocalMachine.split("  12  34 /Applications/My App.app/My App", fields: 2)
        #expect(fields?.1 == "/Applications/My App.app/My App")
        let output = "p10\nf5\nPTCP\nn*:3000\nTST=LISTEN\nTQR=0\nf6\nPTCP\nn[::1]:3000->[::1]:5000\nTST=ESTABLISHED\np20\nf3\nPUDP\nn*:5353\n"
        let sockets = LocalMachine.parseSockets(output)
        #expect(sockets.map(\.listening) == [true, false, false])
        #expect(sockets[0].isPublic && sockets[0].port == 3000)
        #expect(LocalMachine.parseSockets(output, includeUDP: true).last?.listening == true)
    }

    @Test func readsNetstatInAnyLanguage() {
        let sockets = RemoteMachine.parseNetstat("""
          Proto  Local Address          Foreign Address        State           PID
          TCP    0.0.0.0:3000           0.0.0.0:0              LISTENING       10
          TCP    [::]:3000              [::]:0                 LISTENING       10
          TCP    127.0.0.1:5432         0.0.0.0:0              ABHÖREN         20
          TCP    10.0.0.5:50100         1.2.3.4:443            ESTABLISHED     30
          UDP    0.0.0.0:5353           *:*                                    40
        """)
        #expect(sockets.count == 5)
        #expect(sockets.filter(\.listening).map(\.pid) == [10, 10, 20])
        #expect(!sockets[2].isPublic)
    }

    @Test func listsQuietProcessesOnlyOnRequest() {
        let all = [process(10, "node"), process(30, "thing"), process(50, "quiet")]
        let sockets = [
            SocketEntry(pid: 10, port: 3000, address: "127.0.0.1", transport: "TCP", listening: true),
            SocketEntry(pid: 10, port: 3000, address: "*", transport: "TCP", listening: true),
            SocketEntry(pid: 30, port: 50000, address: "10.0.0.1", transport: "TCP", listening: false),
        ]
        let build = { (options: ScanOptions) in
            ProcessListBuilder(isMac: true).build(all, sockets: sockets, history: ProcessHistoryTracker(), options: options)
        }
        var options = ScanOptions()
        #expect(build(options).map(\.pid) == [10, 30])
        #expect(build(options)[0].isPublic)
        options.includePids = [50]
        #expect(build(options).map(\.pid) == [10, 30, 50])
        options.includePids = []
        options.includeAll = true
        #expect(build(options).count == 3)
    }

    @Test func historyStartsOverWhenAPidIsReused() {
        let history = ProcessHistoryTracker()
        history.record(pid: 1, startTime: 1, cpu: 10, memory: 100)
        history.record(pid: 1, startTime: 1, cpu: 30, memory: 300)
        #expect(history.metrics(pid: 1, windowSeconds: 60).avgCPU == 20)
        history.record(pid: 1, startTime: 2, cpu: 5, memory: 5)
        #expect(history.metrics(pid: 1, windowSeconds: 60).sampleCount == 1)
    }
}

@Suite("This Mac", .serialized)
struct LocalMachineTests {
    @Test func scansAndMeasures() async throws {
        let busy = Process()
        busy.executableURL = URL(fileURLWithPath: "/usr/bin/yes")
        busy.standardOutput = FileHandle.nullDevice
        try busy.run()
        defer { busy.terminate() }
        var options = ScanOptions()
        options.includeAll = true
        let machine = LocalMachine()
        _ = try await machine.scan(options)
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let result = try await machine.scan(options)
        #expect(result.processes.count > 50)
        #expect(result.host.totalMemory > result.host.usedMemory && result.host.usedMemory > 0)
        #expect(result.host.cpu > 0 && result.host.cpu <= 100)
        #expect(result.host.uptimeSeconds > 0)
        let p = try #require(result.processes.first { $0.pid == busy.processIdentifier })
        #expect(p.processName == "yes" && p.memoryBytes > 0)
        #expect(p.cpuPercentage > 20 && p.cpuPercentage < 130, "one busy core, was \(p.cpuPercentage)")
        #expect(result.processes.contains { $0.pid == 1 && $0.memoryBytes > 0 })
    }

    @Test func stopsOnlyTheRightProcess() async throws {
        // A shell with a child, to check that the whole tree goes.
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments = ["-c", "sleep 300 & wait"]
        try shell.run()
        try await Task.sleep(nanoseconds: 500_000_000)
        let pid = shell.processIdentifier
        let entry = try #require(Kernel.process(pid))
        let children = LocalMachine.descendants(of: pid, in: Kernel.allProcesses())
        #expect(children.count == 1)

        // A different start time means the PID was reused: it must not be stopped.
        #expect(throws: MachineError.self) { try LocalMachine.killNow(pid: pid, startTime: entry.startTime - 100, mode: .force) }
        #expect(shell.isRunning)
        #expect(throws: MachineError.self) { try LocalMachine.killNow(pid: 1, startTime: 0, mode: .force) }
        try LocalMachine.killNow(pid: pid, startTime: entry.startTime, mode: .tree)
        shell.waitUntilExit()
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(children.allSatisfy { Kernel.process($0) == nil })
    }

    @MainActor @Test func tracksMarkedProcessesUntilTheyExit() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("pcosmos-\(UUID().uuidString)/sessions.json")
        let tracker = ProcessTrackerService(storage: file, defaults: UserDefaults(suiteName: "pcosmos-test-\(UUID().uuidString)")!)
        // Not a system tool: macOS hides the environment of those.
        let app = try #require(ProcessInfo.processInfo.environment["PCOSMOS_TEST_SLEEPER"].map { URL(fileURLWithPath: $0) }, "set PCOSMOS_TEST_SLEEPER")
        let process = Process()
        process.executableURL = app
        process.environment = ["PCOSMOS_TRACK": "1"]
        try process.run()
        defer { process.terminate() }
        for _ in 0..<40 where !tracker.sessions.contains(where: { $0.pid == process.processIdentifier && $0.samples.count > 2 }) {
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        let session = try #require(tracker.sessions.first { $0.pid == process.processIdentifier })
        #expect(session.isAutoTracked && session.samples.count > 2)
        process.terminate()
        for _ in 0..<20 where tracker.session(for: session.id)?.status == .running { try await Task.sleep(nanoseconds: 250_000_000) }
        #expect(tracker.session(for: session.id)?.status != .running)
    }
}
