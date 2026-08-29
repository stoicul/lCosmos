import SwiftUI
import AppKit

// A self-contained script to render transparent vector icon into iconset
struct RenderLogoView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            // Glow layer
            ZStack {
                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0, green: 0.95, blue: 1), Color(red: 0.65, green: 0.2, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.07)
                    .frame(width: size * 0.88, height: size * 0.42)
                    .rotationEffect(.degrees(-45))

                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0, green: 0.95, blue: 1), Color(red: 0.65, green: 0.2, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.07)
                    .frame(width: size * 0.88, height: size * 0.42)
                    .rotationEffect(.degrees(45))

                Circle()
                    .stroke(Color(red: 0, green: 0.95, blue: 1).opacity(0.4), lineWidth: size * 0.035)
                    .frame(width: size * 0.94, height: size * 0.94)
            }
            .blur(radius: size * 0.08)

            // Sharp Foreground
            ZStack {
                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0, green: 0.95, blue: 1), Color(red: 0.65, green: 0.2, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.06)
                    .frame(width: size * 0.88, height: size * 0.42)
                    .rotationEffect(.degrees(-45))

                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0, green: 0.95, blue: 1), Color(red: 0.65, green: 0.2, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.06)
                    .frame(width: size * 0.88, height: size * 0.42)
                    .rotationEffect(.degrees(45))

                Circle()
                    .stroke(Color(red: 0, green: 0.95, blue: 1).opacity(0.5), lineWidth: size * 0.03)
                    .frame(width: size * 0.94, height: size * 0.94)
            }

            // Core sphere
            Circle()
                .fill(RadialGradient(gradient: Gradient(colors: [.white, Color(red: 0, green: 0.95, blue: 1)]), center: .center, startRadius: 0, endRadius: size * 0.14))
                .frame(width: size * 0.28, height: size * 0.28)
                .shadow(color: Color(red: 0, green: 0.95, blue: 1), radius: size * 0.1)

            // Orbit nodes
            Circle()
                .fill(Color(red: 0, green: 0.95, blue: 1))
                .frame(width: size * 0.09, height: size * 0.09)
                .offset(x: -size * 0.32, y: -size * 0.12)

            Circle()
                .fill(Color(red: 0.65, green: 0.2, blue: 1))
                .frame(width: size * 0.09, height: size * 0.09)
                .offset(x: size * 0.32, y: size * 0.12)
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}

func renderToPNG(size: CGFloat, targetPath: String) {
    let view = NSHostingView(rootView: RenderLogoView(size: size))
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
print("✅ Successfully rendered transparent Neon Atomic icons!")
