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
            // Subtle Soft Glow on the glyph
            if showGlow {
                OrbitSocketVectorShape(lineWidth: max(1.5, size * 0.065))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [CosmosTheme.mintTeal.opacity(0.5), CosmosTheme.sapphireBlue.opacity(0.5)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blur(radius: size * 0.1)
            }

            // Crisp Vector Foreground (Option C Motif)
            OrbitSocketVectorShape(lineWidth: max(1.2, size * 0.055))
                .foregroundStyle(
                    LinearGradient(
                        colors: [CosmosTheme.mintTeal, CosmosTheme.sapphireBlue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}

/// Native vector geometry for the Minimalist Orbit Socket (Option C)
private struct OrbitSocketVectorShape: View {
    var lineWidth: CGFloat = 2.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // 1. Central Planet / Cosmic Circle
                Circle()
                    .stroke(lineWidth: lineWidth)
                    .frame(width: w * 0.68, height: h * 0.68)

                // 2. Sweeping Angled Planetary Orbit Ring
                Ellipse()
                    .stroke(lineWidth: lineWidth)
                    .frame(width: w * 0.98, height: h * 0.38)
                    .rotationEffect(.degrees(-35))

                // 3. Central Network Port / Socket Housing
                RoundedRectangle(cornerRadius: max(1.5, w * 0.04))
                    .stroke(lineWidth: max(1.0, lineWidth * 0.85))
                    .frame(width: w * 0.32, height: h * 0.28)

                // 4. Tech Port Pins (3 vertical indicator lines)
                HStack(spacing: max(1.5, w * 0.045)) {
                    Rectangle()
                        .frame(width: max(1.0, lineWidth * 0.6), height: h * 0.12)
                    Rectangle()
                        .frame(width: max(1.0, lineWidth * 0.6), height: h * 0.12)
                    Rectangle()
                        .frame(width: max(1.0, lineWidth * 0.6), height: h * 0.12)
                }
                .offset(y: -h * 0.03)
            }
            .frame(width: w, height: h)
        }
    }
}
