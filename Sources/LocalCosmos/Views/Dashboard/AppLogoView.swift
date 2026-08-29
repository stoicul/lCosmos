import SwiftUI

public struct AppLogoView: View {
    public var size: CGFloat = 32
    public var showGlow: Bool = true

    public init(size: CGFloat = 32, showGlow: Bool = true) {
        self.size = size
        self.showGlow = showGlow
    }

    public var body: some View {
        ZStack {
            // Background Glow Layer (Transparent canvas, only the glyph glows)
            if showGlow {
                AtomicGlyphShape(lineWidth: max(1.5, size * 0.07))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [CosmosTheme.neonCyan.opacity(0.6), CosmosTheme.electricViolet.opacity(0.6)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blur(radius: size * 0.12)
            }

            // Crisp Vector Foreground Glyph
            AtomicGlyphShape(lineWidth: max(1.2, size * 0.06))
                .foregroundStyle(
                    LinearGradient(
                        colors: [CosmosTheme.neonCyan, CosmosTheme.electricViolet],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Luminous Center Socket Sphere
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [.white, CosmosTheme.neonCyan, CosmosTheme.neonCyan.opacity(0.8)]),
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.14
                    )
                )
                .frame(width: size * 0.28, height: size * 0.28)
                .shadow(color: CosmosTheme.neonCyan.opacity(0.9), radius: size * 0.15)

            // Orbit Node Accents
            Circle()
                .fill(CosmosTheme.neonCyan)
                .frame(width: max(2, size * 0.09), height: max(2, size * 0.09))
                .offset(x: -size * 0.32, y: -size * 0.12)
                .shadow(color: CosmosTheme.neonCyan, radius: 2)

            Circle()
                .fill(CosmosTheme.electricViolet)
                .frame(width: max(2, size * 0.09), height: max(2, size * 0.09))
                .offset(x: size * 0.32, y: size * 0.12)
                .shadow(color: CosmosTheme.electricViolet, radius: 2)
        }
        .frame(width: size, height: size)
        .background(Color.clear) // 100% Transparent background (no box/squircle)
    }
}

/// Native vector geometry for the intersecting continuous orbital ellipses
private struct AtomicGlyphShape: View {
    var lineWidth: CGFloat = 2.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // Orbit 1: Rotated -45 degrees
                Ellipse()
                    .stroke(lineWidth: lineWidth)
                    .frame(width: w * 0.88, height: h * 0.42)
                    .rotationEffect(.degrees(-45))

                // Orbit 2: Rotated +45 degrees
                Ellipse()
                    .stroke(lineWidth: lineWidth)
                    .frame(width: w * 0.88, height: h * 0.42)
                    .rotationEffect(.degrees(45))

                // Outer Concentric Guide Ring (subtle)
                Circle()
                    .stroke(lineWidth: max(0.8, lineWidth * 0.5))
                    .opacity(0.4)
                    .frame(width: w * 0.94, height: h * 0.94)
            }
            .frame(width: w, height: h)
        }
    }
}
