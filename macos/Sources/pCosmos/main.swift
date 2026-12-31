import SwiftUI
import AppKit

// ssh runs this app to ask for a password; see `Askpass`.
if Askpass.answerIfAsked() { exit(0) }

if CommandLine.arguments.contains("--scan") || CommandLine.arguments.contains("--cli") {
    var options = ScanOptions()
    options.includeUDP = CommandLine.arguments.contains("--udp")
    let ports = LocalMachine.shared.scanSync(options).processes.filter(\.isListening)
    print("\n🪐 pCosmos - Active Listening Ports (\(ports.count) detected):")
    print("------------------------------------------------------------------------------------------------------------------------")
    // %s expects a C string, so Swift strings are padded by hand.
    func pad(_ text: String, _ width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }
    func row(_ cols: [String]) -> String {
        zip(cols, [7, 7, 25, 20, 12, 0]).map { pad($0, $1) }.joined(separator: " ")
    }
    print(row(["PORT", "PID", "SERVICE", "PROCESS", "MEMORY", "COMMAND"]))
    print("------------------------------------------------------------------------------------------------------------------------")
    for p in ports {
        let cmdTruncated = p.commandLine.count > 50 ? String(p.commandLine.prefix(47)) + "..." : p.commandLine
        let sName = String(p.serviceName.prefix(24))
        let pName = String(p.processName.prefix(19))
        print(row(["\(p.port)", "\(p.pid)", sName, pName, p.formattedMemory, cmdTruncated]))
    }
    print("------------------------------------------------------------------------------------------------------------------------\n")
    fflush(stdout)
    exit(0)
}

MainActor.assumeIsolated {
    LegacyMigration.runIfNeeded()
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
