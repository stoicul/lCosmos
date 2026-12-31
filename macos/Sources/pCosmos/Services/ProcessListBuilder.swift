import Foundation

/// Builds the process list. This Mac and remote servers both end up here, so the interface is the same for both.
public final class ProcessListBuilder {
    private struct Identity: Hashable {
        let name: String
        let command: String
        let executable: String
    }

    private struct Facts {
        let service: ServiceMatch?
        let role: String
    }

    /// Naming a process compares it with many patterns, so the answer is kept while the process is around.
    private var known: [Identity: Facts] = [:]
    private let isMac: Bool
    private let home: String

    public init(isMac: Bool) {
        self.isMac = isMac
        home = isMac ? NSHomeDirectory() : ""
    }

    public func build(_ processes: [RawProcess], sockets: [SocketEntry], history: ProcessHistoryTracker, options: ScanOptions) -> [ProcessPortInfo] {
        var listening: [Int32: [Int: SocketEntry]] = [:]
        var connected = Set<Int32>()
        for socket in sockets {
            connected.insert(socket.pid)
            guard socket.listening else { continue }
            // One row per port: IPv4 and IPv6 are merged, and the address open to other machines wins.
            let current = listening[socket.pid]?[socket.port]
            if current == nil || (socket.isPublic && current?.isPublic == false) {
                listening[socket.pid, default: [:]][socket.port] = socket
            }
        }

        var out: [ProcessPortInfo] = []
        var shown = Set<Int32>()
        var used: [Identity: Facts] = [:]
        for p in processes where p.pid > 0 {
            let identity = Identity(name: p.name, command: p.command, executable: p.executable)
            let facts = known[identity] ?? Facts(
                service: Classifier.matchByName(name: p.name, command: p.command, executable: p.executable),
                role: Classifier.role(name: p.name, command: p.command)
            )
            used[identity] = facts
            let ports = listening[p.pid]?.values.sorted { $0.port < $1.port } ?? []
            let hasSockets = connected.contains(p.pid)
            let tracked = p.command.contains("--track-cosmos")

            if ports.isEmpty && !options.includeAll && !tracked && !options.includePids.contains(p.pid) {
                let keep: Bool
                if let service = facts.service {
                    keep = service.category != .system || hasSockets
                } else {
                    keep = hasSockets || Classifier.matchRuntime(p.name) != nil
                }
                if !keep { continue }
            }

            history.record(pid: p.pid, startTime: p.startTime, cpu: p.cpu, memory: p.memory)
            shown.insert(p.pid)
            let metrics = history.metrics(pid: p.pid, windowSeconds: options.windowSeconds)

            for socket in ports.isEmpty ? [nil] : ports.map(Optional.some) {
                let service = facts.service
                    ?? socket.flatMap { KnownPortsRegistry.lookup($0.port, isMac: isMac) }
                    ?? Classifier.matchRuntime(p.name)
                let label = service ?? (socket != nil
                    ? ServiceMatch(Classifier.unknownService, .other, "Unrecognized service")
                    : ServiceMatch(hasSockets ? "Network client" : "Background process", .other, hasSockets ? "Uses the network" : "No network activity"))
                // Unnamed processes group by app or executable rather than under one shared label.
                let groupService = service?.name ?? Classifier.unknownService
                var project = ""
                if socket != nil || (service != nil && Classifier.isGeneric(label.name)) || label.category == .web {
                    if label.category != .system {
                        project = Classifier.projectFolder(p.workingDirectory, home: home)
                        if project.isEmpty, p.workingDirectory.isEmpty, Classifier.isGeneric(label.name) {
                            project = Classifier.projectFolder(Classifier.scriptFolder(p.command), home: home)
                        }
                    }
                }
                out.append(ProcessPortInfo(
                    port: socket?.port ?? 0,
                    pid: p.pid,
                    parentPid: p.ppid,
                    startTime: p.startTime,
                    processName: p.name,
                    executablePath: p.executable,
                    commandLine: p.command,
                    workingDirectory: p.workingDirectory,
                    user: p.user,
                    transportProtocol: socket?.transport ?? "",
                    localAddress: socket?.address ?? "",
                    isPublic: socket?.isPublic ?? false,
                    serviceName: label.name,
                    category: label.category,
                    serviceDescription: label.description,
                    projectFolderName: project,
                    role: facts.role,
                    appGroup: Classifier.group(name: p.name, service: groupService, project: project, executable: p.executable),
                    isAutoTracked: tracked,
                    cpuPercentage: p.cpu,
                    memoryBytes: p.memory,
                    metrics: metrics
                ))
            }
        }
        known = used
        history.keepOnly(shown)

        // Listening ports first, by number, then everything else by memory.
        return out.sorted { a, b in
            if a.isListening != b.isListening { return a.isListening }
            if a.isListening { return (a.port, a.pid) < (b.port, b.pid) }
            return a.memoryBytes != b.memoryBytes ? a.memoryBytes > b.memoryBytes : a.pid < b.pid
        }
    }
}
