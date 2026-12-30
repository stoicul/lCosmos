import Foundation

/// Carries settings and tracked sessions over from LocalCosmos, the app's name before pCosmos.
/// The old files are copied, not moved, so an old install keeps working.
public enum LegacyMigration {
    private static let doneKey = "pCosmos_MigratedFromLocalCosmos"

    public static func runIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey) else { return }

        // The .app bundle and `swift run` store preferences under different domains.
        for domain in ["com.alexstoia.LocalCosmos", "LocalCosmos"] {
            for (key, value) in defaults.persistentDomain(forName: domain) ?? [:] where key.hasPrefix("LocalCosmos_") {
                let newKey = "pCosmos_" + key.dropFirst("LocalCosmos_".count)
                if defaults.object(forKey: newKey) == nil {
                    defaults.set(value, forKey: newKey)
                }
            }
        }

        let fm = FileManager.default
        if let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            let oldDir = support.appendingPathComponent("LocalCosmos", isDirectory: true)
            let newDir = support.appendingPathComponent("pCosmos", isDirectory: true)
            if fm.fileExists(atPath: oldDir.path), !fm.fileExists(atPath: newDir.path) {
                try? fm.copyItem(at: oldDir, to: newDir)
            }
        }

        defaults.set(true, forKey: doneKey)
    }
}
