import Foundation

/// A saved server. Passwords are never part of it.
public struct HostProfile: Codable, Identifiable, Hashable {
    public var id = UUID().uuidString
    public var name = ""
    public var host = ""
    public var user = ""
    public var port: Int?
    public var keyFile = ""

    public init(host: String = "") {
        self.host = host
    }

    public var title: String { name.isEmpty ? host : name }

    public var keyPath: String { (keyFile as NSString).expandingTildeInPath }

    /// Without stray spaces and quotes from pasting.
    public var cleaned: HostProfile {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.user = user.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.keyFile = keyFile.trimmingCharacters(in: CharacterSet(charactersIn: " \n\t\"'"))
        return copy
    }

    /// Values end up on ssh's command line, so anything that could be read as an option is refused.
    public func validate() throws {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._:-")
        guard !host.isEmpty, !host.hasPrefix("-"), host.allSatisfy(allowed.contains) else {
            throw MachineError(.invalid, "Enter a host name, an IP address or an SSH alias, without spaces.")
        }
        let forbidden = Set("\"'`$;&|<>")
        guard !user.hasPrefix("-"), !user.contains(where: { forbidden.contains($0) || $0.isNewline || $0 == "\0" }) else {
            throw MachineError(.invalid, "The user name contains characters that are not allowed.")
        }
        if let port, !(1...65535).contains(port) {
            throw MachineError(.invalid, "The port must be between 1 and 65535.")
        }
        if !keyFile.isEmpty, !FileManager.default.isReadableFile(atPath: keyPath) {
            throw MachineError(.invalid, "Key file not found: \(keyFile)")
        }
    }
}
