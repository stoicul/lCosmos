import Darwin
import Foundation

/// A server's key, shown to the person before it is trusted.
struct HostKey {
    let fingerprint: String
    let knownHosts: String
}

enum SSH {
    static let executable = "/usr/bin/ssh"

    /// Tests point these elsewhere, to stay away from the real files.
    static var knownHostsOverride: String?
    static var askpassExecutable = Bundle.main.executablePath ?? CommandLine.arguments[0]

    /// Arguments for `ssh`. `options` go in front, because ssh uses the first value it sees for each option.
    static func arguments(for profile: HostProfile, hasSecret: Bool, options: [String] = [], command: String) -> [String] {
        var out = ["-T"]
        func add(_ option: String) { out += ["-o", option] }
        options.forEach(add)
        add("ConnectTimeout=10")
        add("ServerAliveInterval=15")
        add("ServerAliveCountMax=3")
        // Sharing a connection from the person's own ssh settings would leave parts of it behind after closing.
        add("ControlMaster=no")
        add("ControlPath=none")
        add("RemoteCommand=none")
        if hasSecret {
            // ssh asks this same app for the password; see `Askpass`.
            add("BatchMode=no")
            add("NumberOfPasswordPrompts=1")
        } else {
            add("BatchMode=yes")
        }
        if let file = knownHostsOverride { add("UserKnownHostsFile=\"\(file)\"") }
        add("StrictHostKeyChecking=yes")
        if let port = profile.port { out += ["-p", String(port)] }
        if !profile.user.isEmpty { out += ["-l", profile.user] }
        if !profile.keyFile.isEmpty { out += ["-i", profile.keyPath, "-o", "IdentitiesOnly=yes"] }
        return out + ["--", profile.host, command]
    }

    static func process(_ arguments: [String], askpass: Askpass?) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        var environment = ProcessInfo.processInfo.environment
        if let askpass { environment.merge(askpass.environment(executable: askpassExecutable)) { _, new in new } }
        process.environment = environment
        return process
    }

    // MARK: - Host keys

    /// Asks a server for its key without signing in, so the person can check it before trusting it.
    static func fetchHostKey(_ profile: HostProfile) throws -> HostKey {
        try profile.validate()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("pcosmos-\(UUID().uuidString).known_hosts")
        defer { try? FileManager.default.removeItem(at: file) }
        let args = arguments(for: profile, hasSecret: false, options: [
            "StrictHostKeyChecking=accept-new", "UserKnownHostsFile=\"\(file.path)\"", "PreferredAuthentications=none",
        ], command: "exit")
        let process = process(args, askpass: nil)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let errors = Pipe()
        process.standardError = errors
        try process.run()
        let text = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        guard let lines = try? String(contentsOf: file, encoding: .utf8), !lines.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw explain(profile, text)
        }
        // "256 SHA256:abc... host (ED25519)"
        let words = Shell.run("/usr/bin/ssh-keygen", ["-lf", file.path]).split(separator: "\n").first?.split(separator: " ") ?? []
        guard words.count >= 3 else { throw MachineError(.other, "Could not read the server's key.") }
        return HostKey(fingerprint: "\(words[1]) \(words[words.count - 1])", knownHosts: lines)
    }

    /// Records a key the person has confirmed, exactly as it was shown to them.
    static func trust(_ key: HostKey) throws {
        let file: URL
        if let path = knownHostsOverride {
            file = URL(fileURLWithPath: path)
        } else {
            let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            file = folder.appendingPathComponent("known_hosts")
        }
        try append(key.knownHosts, to: file)
    }

    static func append(_ lines: String, to file: URL) throws {
        if !FileManager.default.fileExists(atPath: file.path) {
            FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        let endsClean = try Data(contentsOf: file).last.map { $0 == 10 } ?? true
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(((endsClean ? "" : "\n") + lines.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8))
    }

    // MARK: - Errors

    /// Turns what ssh printed into something a person can act on.
    static func explain(_ profile: HostProfile, _ output: String) -> MachineError {
        let s = output.lowercased()
        let host = profile.host
        let detail = output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .last { !$0.isEmpty && !$0.hasPrefix("**") } ?? ""
        func has(_ needles: String...) -> Bool { needles.contains { s.contains($0) } }

        if has("identification has changed") {
            return MachineError(.hostKeyChanged, "The identity of \(host) has changed since you last connected. If the server was not reinstalled, someone may be intercepting the connection. Check with whoever runs it, then remove the old entry with: ssh-keygen -R \(host)")
        }
        if has("host key verification failed", "host key is known") {
            return MachineError(.hostKey, "\(host) is not in your list of known servers yet.")
        }
        if has("bad permissions", "unprotected private key") {
            return MachineError(.auth, "ssh ignored the key file \(profile.keyFile) because other accounts on this Mac can read it. Fix it with: chmod 600 \(profile.keyFile)")
        }
        if has("permission denied", "access is denied", "too many authentication failures") {
            return MachineError(.auth, "\(host) refused the sign-in. Check the user name, and the password or key.")
        }
        if has("could not resolve", "connection refused", "timed out", "no route to host", "network is unreachable") {
            return MachineError(.unreachable, "Could not reach \(host). \(detail)")
        }
        if has("not recognized", "not found", "no such file"), has("powershell") {
            return MachineError(.notWindows, "Signed in to \(host), but it has no Windows PowerShell. Only Windows servers are supported for now.")
        }
        return MachineError(.lost, "The connection to \(host) was closed.\(detail.isEmpty ? "" : " \(detail)")")
    }
}

/// A running ssh process with its output collected in the background.
final class SSHProcess {
    let process: Process
    private let input = Pipe()
    private let lock = NSLock()
    private var errorText = Data()

    /// `onLine` is called for every line the server prints, and once with nil when the output ends.
    init(_ process: Process, onLine: ((Data?) -> Void)?) throws {
        self.process = process
        let errors = Pipe()
        process.standardInput = input
        process.standardError = errors
        let output = onLine == nil ? nil : Pipe()
        if let output { process.standardOutput = output } else { process.standardOutput = FileHandle.nullDevice }
        // Writing after the server hung up is an error to handle, not a reason to end the app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        do {
            try process.run()
        } catch {
            throw MachineError(.other, "Could not start the connection: \(error.localizedDescription)")
        }
        Self.read(errors) { [weak self] chunk in
            guard let self, let chunk else { return }
            self.lock.lock()
            self.errorText.append(chunk)
            if self.errorText.count > 16_384 { self.errorText.removeFirst(self.errorText.count - 4096) }
            self.lock.unlock()
        }
        if let output, let onLine {
            var pending = Data()
            Self.read(output) { chunk in
                guard var rest = chunk?[...] else { return onLine(nil) }
                while let end = rest.firstIndex(of: 10) {
                    pending.append(rest[..<end])
                    onLine(pending)
                    pending = Data()
                    rest = rest[(end + 1)...]
                }
                pending.append(rest)
            }
        }
    }

    private static func read(_ pipe: Pipe, _ handler: @escaping (Data?) -> Void) {
        let thread = Thread {
            let fd = pipe.fileHandleForReading.fileDescriptor
            var buffer = [UInt8](repeating: 0, count: 65_536)
            while true {
                let count = Darwin.read(fd, &buffer, buffer.count)
                if count > 0 { handler(Data(buffer[..<count])); continue }
                if count < 0, errno == EINTR { continue }
                break
            }
            handler(nil)
            withExtendedLifetime(pipe) {}
        }
        thread.name = "pcosmos.ssh"
        thread.start()
    }

    var errors: String {
        lock.lock()
        defer { lock.unlock() }
        return String(decoding: errorText, as: UTF8.self)
    }

    func write(_ text: String) throws {
        try input.fileHandleForWriting.write(contentsOf: Data(text.utf8))
    }

    func stop() {
        try? input.fileHandleForWriting.close()
        if process.isRunning { process.terminate() }
    }

    deinit { stop() }
}
