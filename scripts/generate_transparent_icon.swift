import SwiftUI
import AppKit

struct RenderVariantALogoView: View {
    let size: CGFloat

    var body: some View {
        let lineWidth = size * 0.06
        let teal = Color(red: 0.06, green: 0.70, blue: 0.55)
        let navy = Color(red: 0.10, green: 0.18, blue: 0.36)

        ZStack {
            // 1. Solid Outer Orbital Ring
            Ellipse()
                .stroke(teal, lineWidth: lineWidth)
                .frame(width: size * 0.98, height: size * 0.44)
                .rotationEffect(.degrees(-30))

            // 2. Solid Central Planetary Disc (Concentric Rings)
            Circle()
                .stroke(navy, lineWidth: lineWidth * 1.3)
                .frame(width: size * 0.64, height: size * 0.64)

            Circle()
                .stroke(teal, lineWidth: lineWidth * 0.9)
                .frame(width: size * 0.50, height: size * 0.50)

            // 3. Port Socket Base & 4 Pins
            VStack(spacing: size * 0.02) {
                HStack(spacing: size * 0.035) {
                    Capsule().fill(teal).frame(width: lineWidth * 0.8, height: size * 0.11)
                    Capsule().fill(teal).frame(width: lineWidth * 0.8, height: size * 0.11)
                    Capsule().fill(teal).frame(width: lineWidth * 0.8, height: size * 0.11)
                    Capsule().fill(teal).frame(width: lineWidth * 0.8, height: size * 0.11)
                }

                RoundedRectangle(cornerRadius: size * 0.02)
                    .fill(navy)
                    .frame(width: size * 0.24, height: size * 0.09)
            }
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}

func renderToPNG(size: CGFloat, targetPath: String) {
    let view = NSHostingView(rootView: RenderVariantALogoView(size: size))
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
print("✅ Variant A Flat Solid Orbital Port Node icons generated!")
