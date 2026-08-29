import SwiftUI

public enum CosmosTheme {
    // Minimalist Orbital Palette
    public static let royalBlue = Color(red: 0.14, green: 0.39, blue: 0.92) // #2563EB
    public static let deepCharcoal = Color(red: 0.08, green: 0.10, blue: 0.16) // #141A29
    public static let lightBlueAccent = Color(red: 0.23, green: 0.51, blue: 0.96) // #3B82F6

    // Network State Dot Colors
    public static let stateActive = Color(red: 0.06, green: 0.78, blue: 0.50) // #10B981 Active / Listening (Green)
    public static let stateWarning = Color(red: 0.96, green: 0.62, blue: 0.07) // #F59E0B Standby / Connecting (Amber)
    public static let stateConnected = Color(red: 0.20, green: 0.55, blue: 0.98) // #3B82F6 Established / Synced (Blue)

    public static let subtleBorder = Color.primary.opacity(0.12)
}
