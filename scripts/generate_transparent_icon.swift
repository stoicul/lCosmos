import SwiftUI
import AppKit

struct RenderMinimalistOrbitalLogoView: View {
    let size: CGFloat

    var body: some View {
        let strokeWidth = size * 0.08
        let orbitWidth = size * 0.045
        let royalBlue = Color(red: 0.14, green: 0.39, blue: 0.92)
        let charcoal = Color(red: 0.08, green: 0.10, blue: 0.16)

        ZStack {
            // 1. Planetary Orbit Ellipse (Royal Blue)
            Ellipse()
                .stroke(royalBlue, lineWidth: orbitWidth)
                .frame(width: size * 0.98, height: size * 0.44)
                .rotationEffect(.degrees(-32))

            // 2. Central Cosmos Ring
            Circle()
                .stroke(charcoal, lineWidth: strokeWidth)
                .frame(width: size * 0.66, height: size * 0.66)

            // 3. Port Socket Cut-out Notch
            VStack(spacing: size * 0.04) {
                Rectangle()
                    .fill(royalBlue)
                    .frame(width: strokeWidth * 0.9, height: size * 0.14)
                Rectangle()
                    .fill(royalBlue)
                    .frame(width: strokeWidth * 0.9, height: size * 0.14)
            }
            .rotationEffect(.degrees(45))
            .offset(x: size * 0.20, y: size * 0.20)
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}

func renderToPNG(size: CGFloat, targetPath: String) {
    let view = NSHostingView(rootView: RenderMinimalistOrbitalLogoView(size: size))
    view.frame = CGRect(x: 0, y: 0, width: size, height: size)

    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let pngData = rep.representation(using: .png, properties: [:]) else { return }
    try? pngData.write(to: URL(fileURLWithPath: targetPath))
}

let iconsetDir = "Assets/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, s) in sizes {
    renderToPNG(size: s, targetPath: "\(iconsetDir)/\(name)")
}

renderToPNG(size: 256, targetPath: "Assets/app_icon.png")
print("✅ Minimalist Orbital icons generated!")
