import SwiftUI

public enum CosmosTheme {
    // Refined Developer Palette: Electric Teal Mint & Deep Sapphire Blue
    public static let mintTeal = Color(red: 0.0, green: 0.96, blue: 0.63) // #00F5A0
    public static let sapphireBlue = Color(red: 0.22, green: 0.51, blue: 0.96) // #3B82F6
    public static let deepIndigo = Color(red: 0.31, green: 0.27, blue: 0.90) // #4F46E5
    public static let darkSurface = Color(red: 0.09, green: 0.10, blue: 0.14)
    public static let darkCard = Color(red: 0.13, green: 0.14, blue: 0.20)
    public static let subtleBorder = Color(red: 0.0, green: 0.96, blue: 0.63).opacity(0.25)

    public static let brandGradient = LinearGradient(
        colors: [mintTeal, sapphireBlue],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let accentGradient = LinearGradient(
        colors: [mintTeal, sapphireBlue, deepIndigo],
        startPoint: .leading,
        endPoint: .trailing
    )
}
