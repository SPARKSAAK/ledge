import SwiftUI

/// Hardware-continuous notch silhouette with concave top-ear fillets flush to `y = 0`
/// and continuous squircle bottom corners, or a floating pill on non-notch displays.
struct NotchShape: Shape {
    var earRadius: CGFloat
    var bottomCornerRadius: CGFloat
    var isFloatingPill: Bool

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomCornerRadius) }
        set {
            earRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }

        if isFloatingPill {
            let clampedRadius = min(bottomCornerRadius, rect.width * 0.5, rect.height * 0.5)
            return Path(
                roundedRect: rect,
                cornerRadius: clampedRadius,
                style: .continuous
            )
        }

        let ear = max(0, min(earRadius, rect.width * 0.15, rect.height * 0.45))
        let bodyWidth = max(0, rect.width - ear * 2)
        let bottomR = max(0, min(bottomCornerRadius, bodyWidth * 0.5, rect.height - ear))

        // Continuous squircle cubic Bezier handle factor (~0.62 yields smoother G2-like curvature than circular 0.552).
        let squircleHandle: CGFloat = 0.62
        let handleOffset = bottomR * (1 - squircleHandle)

        let leftBodyX = rect.minX + ear
        let rightBodyX = rect.maxX - ear

        var path = Path()

        // Start at outer tip of left concave ear flush to y = 0.
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Left concave outward-flaring ear fillet.
        path.addQuadCurve(
            to: CGPoint(x: leftBodyX, y: rect.minY + ear),
            control: CGPoint(x: leftBodyX, y: rect.minY)
        )

        // Left vertical edge down to bottom-left corner.
        path.addLine(to: CGPoint(x: leftBodyX, y: rect.maxY - bottomR))

        // Bottom-left continuous squircle corner.
        path.addCurve(
            to: CGPoint(x: leftBodyX + bottomR, y: rect.maxY),
            control1: CGPoint(x: leftBodyX, y: rect.maxY - handleOffset),
            control2: CGPoint(x: leftBodyX + handleOffset, y: rect.maxY)
        )

        // Bottom horizontal edge.
        path.addLine(to: CGPoint(x: rightBodyX - bottomR, y: rect.maxY))

        // Bottom-right continuous squircle corner.
        path.addCurve(
            to: CGPoint(x: rightBodyX, y: rect.maxY - bottomR),
            control1: CGPoint(x: rightBodyX - handleOffset, y: rect.maxY),
            control2: CGPoint(x: rightBodyX, y: rect.maxY - handleOffset)
        )

        // Right vertical edge up to right concave ear.
        path.addLine(to: CGPoint(x: rightBodyX, y: rect.minY + ear))

        // Right concave outward-flaring ear fillet flush to y = 0.
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rightBodyX, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
