#!/usr/bin/env swift
import AppKit
import Foundation

let fm = FileManager.default
let iconsetURL = URL(fileURLWithPath: "Assets/AppIcon.iconset")
try? fm.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func renderIcon(size: Int, outputURL: URL) {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    if let ctx = NSGraphicsContext.current?.cgContext {
        let p: (CGFloat, CGFloat) -> CGPoint = { x, y in
            // Convert 0..100 top-down coordinates into Y-up CoreGraphics coordinates
            CGPoint(x: x * 0.01 * s, y: (100.0 - y) * 0.01 * s)
        }

        // 1. Rounded dark-navy background card with royal-blue border
        let rect = CGRect(x: 0, y: 0, width: s, height: s)
        let bgPath = CGPath(
            roundedRect: rect.insetBy(dx: s * 0.06, dy: s * 0.06),
            cornerWidth: s * 0.22,
            cornerHeight: s * 0.22,
            transform: nil
        )
        ctx.addPath(bgPath)
        ctx.setFillColor(NSColor(srgbRed: 0.071, green: 0.090, blue: 0.149, alpha: 1.0).cgColor)
        ctx.fillPath()

        ctx.addPath(bgPath)
        ctx.setStrokeColor(NSColor(srgbRed: 0.051, green: 0.580, blue: 0.533, alpha: 0.82).cgColor)
        ctx.setLineWidth(max(1.5, s * 0.02))
        ctx.strokePath()

        // 2. Tilted emerald-teal orbital ring (-32 deg in Y-up matches +32 deg in Y-down)
        let center = CGPoint(x: s / 2, y: s / 2)
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -32 * .pi / 180)
        ctx.setStrokeColor(NSColor(srgbRed: 0.204, green: 0.827, blue: 0.600, alpha: 1.0).cgColor)
        ctx.setLineWidth(max(2.0, s * 0.045))
        ctx.strokeEllipse(in: CGRect(x: -s * 0.38, y: -s * 0.14, width: s * 0.76, height: s * 0.28))
        ctx.restoreGState()

        // 3. Planet core with subtle radial halo (#134E4A -> #141A29) and teal ring
        let coreR = s * 0.22
        let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
        ctx.saveGState()
        ctx.addEllipse(in: coreRect)
        ctx.clip()
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let gradColors = [
            NSColor(srgbRed: 0.075, green: 0.306, blue: 0.290, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.078, green: 0.102, blue: 0.161, alpha: 1.0).cgColor,
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0]) {
            let gradCenter = p(50.0, 45.0)
            ctx.drawRadialGradient(
                gradient,
                startCenter: gradCenter,
                startRadius: 0,
                endCenter: gradCenter,
                endRadius: coreR * 1.15,
                options: [.drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        ctx.setStrokeColor(NSColor(srgbRed: 0.051, green: 0.580, blue: 0.533, alpha: 1.0).cgColor)
        ctx.setLineWidth(max(2.0, s * 0.05))
        ctx.strokeEllipse(in: coreRect)

        // 4. Scientific serifed 'p' with the star as its nucleus (Observatory variant)
        let stem = CGMutablePath()
        stem.move(to: p(46.6, 36.2))
        stem.addLine(to: p(46.6, 64.0))
        stem.addLine(to: p(42.6, 64.0))
        stem.addLine(to: p(42.6, 41.0))
        stem.addLine(to: p(39.4, 41.0))
        stem.addCurve(to: p(42.6, 38.0), control1: p(39.6, 39.4), control2: p(40.6, 38.3))
        stem.closeSubpath()

        let glyphColor = NSColor(srgbRed: 0.941, green: 0.976, blue: 1.0, alpha: 1.0).cgColor
        ctx.addPath(stem)
        ctx.setFillColor(glyphColor)
        ctx.fillPath()

        let nodeCenter = p(52.4, 46.6)
        let bowlR = s * 0.078
        ctx.setStrokeColor(glyphColor)
        ctx.setLineWidth(s * 0.04)
        ctx.strokeEllipse(in: CGRect(x: nodeCenter.x - bowlR, y: nodeCenter.y - bowlR, width: bowlR * 2, height: bowlR * 2))

        // 5. Orbital emerald-teal node + soft halo
        let haloR = max(2.2, s * 0.044)
        ctx.setFillColor(NSColor(srgbRed: 0.204, green: 0.827, blue: 0.600, alpha: 0.22).cgColor)
        ctx.fillEllipse(in: CGRect(x: nodeCenter.x - haloR, y: nodeCenter.y - haloR, width: haloR * 2, height: haloR * 2))

        let nodeR = max(1.4, s * 0.025)
        ctx.setFillColor(NSColor(srgbRed: 0.204, green: 0.827, blue: 0.600, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: nodeCenter.x - nodeR, y: nodeCenter.y - nodeR, width: nodeR * 2, height: nodeR * 2))
    }
    NSGraphicsContext.restoreGraphicsState()
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: outputURL)
    }
}

let specs: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

for (px, filename) in specs {
    renderIcon(size: px, outputURL: iconsetURL.appendingPathComponent(filename))
}

renderIcon(size: 512, outputURL: URL(fileURLWithPath: "Assets/app_icon.png"))

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetURL.path, "-o", "Assets/AppIcon.icns"]
try? proc.run()
proc.waitUntilExit()
print("✅ Observatory 'p' AppIcon assets generated!")
