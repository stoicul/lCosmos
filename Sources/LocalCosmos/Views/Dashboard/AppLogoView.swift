import SwiftUI

public struct AppLogoView: View {
    public var size: CGFloat = 32

    public init(size: CGFloat = 32) {
        self.size = size
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let lineWidth = max(1.2, size * 0.06)

            ZStack {
                // 1. Solid Outer Orbital Ring (Sweeping ellipse angled at -30 deg)
                Ellipse()
                    .stroke(CosmosTheme.techTeal, lineWidth: lineWidth)
                    .frame(width: w * 0.98, height: h * 0.44)
                    .rotationEffect(.degrees(-30))

                // 2. Solid Central Planetary Disc (Concentric Rings)
                Circle()
                    .stroke(CosmosTheme.deepNavy, lineWidth: lineWidth * 1.3)
                    .frame(width: w * 0.64, height: h * 0.64)

                Circle()
                    .stroke(CosmosTheme.techTeal, lineWidth: lineWidth * 0.9)
                    .frame(width: w * 0.50, height: h * 0.50)

                // 3. Port Socket Base & 4 Pins (Flat Solid Vector Geometry)
                VStack(spacing: max(1.0, size * 0.02)) {
                    // 4 Vertical Socket Pins
                    HStack(spacing: max(1.5, size * 0.035)) {
                        Capsule().fill(CosmosTheme.techTeal).frame(width: lineWidth * 0.8, height: h * 0.11)
                        Capsule().fill(CosmosTheme.techTeal).frame(width: lineWidth * 0.8, height: h * 0.11)
                        Capsule().fill(CosmosTheme.techTeal).frame(width: lineWidth * 0.8, height: h * 0.11)
                        Capsule().fill(CosmosTheme.techTeal).frame(width: lineWidth * 0.8, height: h * 0.11)
                    }

                    // Lower Port Socket Housing
                    RoundedRectangle(cornerRadius: max(1.0, size * 0.02))
                        .fill(CosmosTheme.deepNavy)
                        .frame(width: w * 0.24, height: h * 0.09)
                }
            }
            .frame(width: w, height: h)
        }
        .frame(width: size, height: size)
        .background(Color.clear) // Pure transparency
    }
}
