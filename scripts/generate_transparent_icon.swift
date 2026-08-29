import SwiftUI
import AppKit

struct RenderOptionCLogoView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            // Glow layer
            ZStack {
                Circle()
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.065)
                    .frame(width: size * 0.68, height: size * 0.68)

                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.065)
                    .frame(width: size * 0.98, height: size * 0.38)
                    .rotationEffect(.degrees(-35))

                RoundedRectangle(cornerRadius: size * 0.04)
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.055)
                    .frame(width: size * 0.32, height: size * 0.28)
            }
            .blur(radius: size * 0.08)

            // Crisp Foreground
            ZStack {
                Circle()
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.055)
                    .frame(width: size * 0.68, height: size * 0.68)

                Ellipse()
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.055)
                    .frame(width: size * 0.98, height: size * 0.38)
                    .rotationEffect(.degrees(-35))

                RoundedRectangle(cornerRadius: size * 0.04)
                    .stroke(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size * 0.045)
                    .frame(width: size * 0.32, height: size * 0.28)

                HStack(spacing: size * 0.045) {
                    Rectangle().frame(width: size * 0.03, height: size * 0.12)
                    Rectangle().frame(width: size * 0.03, height: size * 0.12)
                    Rectangle().frame(width: size * 0.03, height: size * 0.12)
                }
                .foregroundStyle(LinearGradient(colors: [Color(red: 0.0, green: 0.96, blue: 0.63), Color(red: 0.22, green: 0.51, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .offset(y: -size * 0.03)
            }
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}

func renderToPNG(size: CGFloat, targetPath: String) {
    let view = NSHostingView(rootView: RenderOptionCLogoView(size: size))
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
print("✅ Option C Minimalist Orbit Socket icons generated!")
