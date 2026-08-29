import SwiftUI
import AppKit

if CommandLine.arguments.contains("--scan") || CommandLine.arguments.contains("--cli") {
    let ports = PortScannerService.shared.scanListeningPortsSync()
    print("\n🪐 LocalCosmos - Active Listening Ports (\(ports.count) detected):")
    print("------------------------------------------------------------------------------------------------------------------------")
    print(String(format: "%-7s %-7s %-25s %-20s %-12s %s", "PORT", "PID", "SERVICE", "PROCESS", "MEMORY", "COMMAND"))
    print("------------------------------------------------------------------------------------------------------------------------")
    for p in ports {
        let cmdTruncated = p.commandLine.count > 50 ? String(p.commandLine.prefix(47)) + "..." : p.commandLine
        let sName = String(p.serviceName.prefix(24))
        let pName = String(p.processName.prefix(19))
        print(String(format: "%-7d %-7d %-25s %-20s %-12s %s",
                     p.port,
                     p.pid,
                     sName,
                     pName,
                     p.formattedMemory,
                     cmdTruncated))
    }
    print("------------------------------------------------------------------------------------------------------------------------\n")
    fflush(stdout)
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
