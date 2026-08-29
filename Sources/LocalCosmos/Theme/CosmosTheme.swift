import SwiftUI

public enum CosmosTheme {
    // Brand Neon Colors
    public static let neonCyan = Color(red: 0.0, green: 0.95, blue: 1.0)
    public static let electricViolet = Color(red: 0.65, green: 0.2, blue: 1.0)
    public static let neonPink = Color(red: 1.0, green: 0.15, blue: 0.65)
    public static let deepIndigo = Color(red: 0.08, green: 0.08, blue: 0.14)
    public static let midnightCard = Color(red: 0.12, green: 0.13, blue: 0.20)
    public static let glowingBorder = Color(red: 0.0, green: 0.95, blue: 1.0).opacity(0.3)

    public static let brandGradient = LinearGradient(
        colors: [neonCyan, electricViolet],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let accentGradient = LinearGradient(
        colors: [neonCyan, electricViolet, neonPink],
        startPoint: .leading,
        endPoint: .trailing
    )
}
