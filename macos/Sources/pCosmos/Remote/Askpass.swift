import Darwin
import Foundation

/// Hands a password to ssh without writing it to disk or showing it in the environment.
///
/// ssh runs pCosmos itself to ask for a password (`SSH_ASKPASS`). That copy reads the answer from a named pipe
/// that only this account can open, and that is gone as soon as the connection is made.
final class Askpass {
    static let environmentKey = "PCOSMOS_ASKPASS"

    private let folder: URL
    private let path: String
    private let descriptor: Int32

    init(secret: String) throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("pcosmos-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        path = folder.appendingPathComponent("answer").path
        // Reading and writing, so opening does not wait for the other side.
        guard mkfifo(path, 0o600) == 0, case let fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC), fd >= 0 else {
            try? FileManager.default.removeItem(at: folder)
            throw MachineError(.other, "Could not prepare the sign-in.")
        }
        descriptor = fd
        // ssh may ask more than once, for example for a key and then for the account.
        let line = Array((secret + "\n").utf8)
        for _ in 0..<min(12, max(1, 4000 / line.count)) {
            _ = line.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        }
    }

    deinit {
        close(descriptor)
        try? FileManager.default.removeItem(at: folder)
    }

    func environment(executable: String) -> [String: String] {
        ["SSH_ASKPASS": executable, "SSH_ASKPASS_REQUIRE": "force", "DISPLAY": "pcosmos", Self.environmentKey: path]
    }

    /// The other side: when ssh runs this app to ask for a password, prints it. Returns false on a normal start.
    static func answerIfAsked() -> Bool {
        guard let path = ProcessInfo.processInfo.environment[environmentKey] else { return false }
        let fd = open(path, O_RDONLY | O_NONBLOCK)
        guard fd >= 0 else { exit(1) }
        var answer: [UInt8] = []
        var byte: UInt8 = 0
        // One byte at a time, to leave the next line for the next question.
        while read(fd, &byte, 1) == 1 {
            answer.append(byte)
            if byte == 10 { break }
        }
        guard answer.last == 10 else { exit(1) }
        FileHandle.standardOutput.write(Data(answer))
        return true
    }
}
