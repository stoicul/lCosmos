import SwiftUI

public struct AppLogoView: View {
    public var size: CGFloat = 30

    public init(size: CGFloat = 30) {
        self.size = size
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let strokeWidth = max(1.5, size * 0.08)
            let orbitWidth = max(1.2, size * 0.045)

            ZStack {
                // 1. Razor-Thin Sweeping Planetary Orbit Ellipse (Royal Blue)
                Ellipse()
                    .stroke(CosmosTheme.royalBlue, lineWidth: orbitWidth)
                    .frame(width: w * 0.98, height: h * 0.44)
                    .rotationEffect(.degrees(-32))

                // 2. Bold Central Cosmos Ring (Solid Dark Slate)
                Circle()
                    .stroke(CosmosTheme.deepCharcoal, lineWidth: strokeWidth)
                    .frame(width: w * 0.66, height: h * 0.66)

                // 3. Port Socket Cut-out Notch (Parallel pin notch at bottom right)
                VStack(spacing: max(1.5, size * 0.04)) {
                    Rectangle()
                        .fill(CosmosTheme.royalBlue)
                        .frame(width: max(1.5, strokeWidth * 0.9), height: h * 0.14)
                    Rectangle()
                        .fill(CosmosTheme.royalBlue)
                        .frame(width: max(1.5, strokeWidth * 0.9), height: h * 0.14)
                }
                .rotationEffect(.degrees(45))
                .offset(x: w * 0.20, y: h * 0.20)
            }
            .frame(width: w, height: h)
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}
