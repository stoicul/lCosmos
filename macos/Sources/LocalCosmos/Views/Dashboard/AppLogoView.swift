import SwiftUI

public struct AppLogoView: View {
    public var size: CGFloat = 30
    public var withCard: Bool = false

    public init(size: CGFloat = 30, withCard: Bool = false) {
        self.size = size
        self.withCard = withCard
    }

    public var body: some View {
        Canvas { ctx, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let center = CGPoint(x: w / 2, y: h / 2)

            if withCard {
                let cardRect = CGRect(x: w * 0.06, y: h * 0.06, width: w * 0.88, height: h * 0.88)
                let cardPath = Path(roundedRect: cardRect, cornerRadius: w * 0.22)
                ctx.fill(cardPath, with: .color(CosmosTheme.observatoryCardFill))
                ctx.stroke(
                    cardPath,
                    with: .color(CosmosTheme.observatoryCoreRing.opacity(0.82)),
                    lineWidth: max(1.0, size * 0.02)
                )
            }

            var ring = Path()
            let ringW = withCard ? w * 0.76 : w * 0.88
            let ringH = withCard ? h * 0.28 : h * 0.34
            ring.addEllipse(in: CGRect(x: -ringW / 2, y: -ringH / 2, width: ringW, height: ringH))
            let ringTransform = CGAffineTransform(translationX: center.x, y: center.y)
                .rotated(by: 32 * .pi / 180)
            ctx.stroke(
                ring.applying(ringTransform),
                with: .color(CosmosTheme.skyAccent),
                lineWidth: max(1.1, size * (withCard ? 0.045 : 0.055))
            )

            let coreR = w * (withCard ? 0.22 : 0.27)
            let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
            let corePath = Path(ellipseIn: coreRect)
            let gradCenter = CGPoint(x: w * 0.50, y: h * 0.45)
            ctx.fill(
                corePath,
                with: .radialGradient(
                    Gradient(colors: [CosmosTheme.observatoryCoreHighlight, CosmosTheme.observatoryCoreBase]),
                    center: gradCenter,
                    startRadius: 0,
                    endRadius: coreR * 1.15
                )
            )
            ctx.stroke(
                corePath,
                with: .color(CosmosTheme.observatoryCoreRing),
                lineWidth: max(1.2, size * (withCard ? 0.050 : 0.062))
            )

            // Scale 0..100 Observatory glyph coordinates 1.2x around (50, 50) when bare mark
            let glyphScale: CGFloat = withCard ? 1.0 : 1.2
            let pt: (CGFloat, CGFloat) -> CGPoint = { x, y in
                let sx = 50.0 + (x - 50.0) * glyphScale
                let sy = 50.0 + (y - 50.0) * glyphScale
                return CGPoint(x: sx * 0.01 * w, y: sy * 0.01 * h)
            }

            var lPath = Path()
            lPath.move(to: pt(49.0, 35.6))
            lPath.addLine(to: pt(49.0, 55.2))
            lPath.addCurve(to: pt(53.3, 59.1), control1: pt(49.0, 57.8), control2: pt(50.5, 59.1))
            lPath.addCurve(to: pt(56.5, 58.2), control1: pt(54.5, 59.1), control2: pt(55.6, 58.8))
            lPath.addLine(to: pt(57.5, 61.2))
            lPath.addCurve(to: pt(52.2, 62.5), control1: pt(56.0, 62.0), control2: pt(54.2, 62.5))
            lPath.addCurve(to: pt(45.0, 55.3), control1: pt(47.4, 62.5), control2: pt(45.0, 59.9))
            lPath.addLine(to: pt(45.0, 40.4))
            lPath.addLine(to: pt(41.8, 40.4))
            lPath.addCurve(to: pt(45.0, 37.4), control1: pt(42.0, 38.8), control2: pt(43.0, 37.7))
            lPath.closeSubpath()

            ctx.fill(lPath, with: .color(Color(red: 0.941, green: 0.976, blue: 1.0)))

            let nodeCenter = pt(57.6, 43.8)
            let haloR = max(1.1, size * (withCard ? 0.044 : 0.053))
            let haloRect = CGRect(x: nodeCenter.x - haloR, y: nodeCenter.y - haloR, width: haloR * 2, height: haloR * 2)
            ctx.fill(Path(ellipseIn: haloRect), with: .color(CosmosTheme.skyAccent.opacity(0.22)))

            let nodeR = max(0.7, size * (withCard ? 0.025 : 0.030))
            let nodeRect = CGRect(x: nodeCenter.x - nodeR, y: nodeCenter.y - nodeR, width: nodeR * 2, height: nodeR * 2)
            ctx.fill(Path(ellipseIn: nodeRect), with: .color(CosmosTheme.skyAccent))
        }
        .frame(width: size, height: size)
        .background(Color.clear)
    }
}
