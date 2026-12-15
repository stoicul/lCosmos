import SwiftUI

public enum CosmosTheme {
    // Minimalist Orbital Palette
    public static let royalBlue = Color(red: 0.14, green: 0.39, blue: 0.92) // #2563EB
    public static let deepCharcoal = Color(red: 0.08, green: 0.10, blue: 0.16) // #141A29
    public static let lightBlueAccent = Color(red: 0.23, green: 0.51, blue: 0.96) // #3B82F6
    public static let skyAccent = Color(red: 0.204, green: 0.827, blue: 0.600) // #34D399 (Emerald-Teal)
    public static let observatoryCoreHighlight = Color(red: 0.075, green: 0.306, blue: 0.290) // #134E4A
    public static let observatoryCoreBase = Color(red: 0.078, green: 0.102, blue: 0.161) // #141A29
    public static let observatoryCoreRing = Color(red: 0.051, green: 0.580, blue: 0.533) // #0D9488
    public static let observatoryCardFill = Color(red: 0.071, green: 0.090, blue: 0.149) // #121726

    // Network State Dot Colors
    public static let stateActive = Color(red: 0.06, green: 0.78, blue: 0.50) // #10B981 Active / Listening (Green)
    public static let stateWarning = Color(red: 0.96, green: 0.62, blue: 0.07) // #F59E0B Standby / Connecting (Amber)
    public static let stateConnected = Color(red: 0.20, green: 0.55, blue: 0.98) // #3B82F6 Established / Synced (Blue)

    public static let subtleBorder = Color.primary.opacity(0.12)
}
