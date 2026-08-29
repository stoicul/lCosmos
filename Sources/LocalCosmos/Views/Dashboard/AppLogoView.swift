import SwiftUI
import AppKit

public struct AppLogoView: View {
    public var size: CGFloat = 32

    public init(size: CGFloat = 32) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let image = loadAppIcon() {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
                    .shadow(color: Color.cyan.opacity(0.35), radius: 4, x: 0, y: 2)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.22)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.1, green: 0.12, blue: 0.18), Color(red: 0.05, green: 0.06, blue: 0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.22)
                                .strokeBorder(Color.cyan.opacity(0.5), lineWidth: 1)
                        )
                        .frame(width: size, height: size)

                    Image(systemName: "atom")
                        .font(.system(size: size * 0.55, weight: .semibold))
                        .foregroundColor(.cyan)
                }
            }
        }
    }

    private func loadAppIcon() -> NSImage? {
        // Try Bundle resources first
        if let resourcePath = Bundle.main.path(forResource: "app_icon", ofType: "png"),
           let img = NSImage(contentsOfFile: resourcePath) {
            return img
        }

        // Try local Assets folder fallback during development
        let localPath = "Assets/app_icon.png"
        if FileManager.default.fileExists(atPath: localPath),
           let img = NSImage(contentsOfFile: localPath) {
            return img
        }

        return nil
    }
}
