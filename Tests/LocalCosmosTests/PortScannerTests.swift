import Testing
@testable import LocalCosmos

@Suite("Port Scanner & Matcher Tests")
struct PortScannerTests {
    @Test("Service categorization and matching")
    func testKnownPortMatching() {
        let nextMatch = KnownPortsRegistry.matchService(port: 3000, processName: "node", commandLine: "next-server")
        #expect(nextMatch.category == .web)

        let viteMatch = KnownPortsRegistry.matchService(port: 5173, processName: "node", commandLine: "node .../vite")
        #expect(viteMatch.category == .web)

        let pgMatch = KnownPortsRegistry.matchService(port: 5432, processName: "postgres", commandLine: "postgres -D /data")
        #expect(pgMatch.category == .database)

        let pyMatch = KnownPortsRegistry.matchService(port: 8000, processName: "Python", commandLine: "uvicorn app:main --port 8000")
        #expect(pyMatch.category == .backend)

        let redisMatch = KnownPortsRegistry.matchService(port: 6379, processName: "redis-server", commandLine: "redis-server *:6379")
        #expect(redisMatch.category == .database)
    }

    @Test("Live port scan execution")
    func testLiveScannerExecutes() async {
        let results = await PortScannerService.shared.scanListeningPorts()
        #expect(!results.isEmpty)
        print("Successfully scanned \(results.count) ports on system")
    }
}
