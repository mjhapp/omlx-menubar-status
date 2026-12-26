import Foundation

/// Persisted origin of the top-placement bar window, in AppKit global
/// screen coordinates. Restored on launch and clamped to the screen it
/// lands on, so a stale position (external display unplugged) can never
/// strand the window off screen.
struct TopBarPosition: Codable, Equatable, Sendable {
    var x: Double
    var y: Double
}

/// Pure placement math for the top-placement bar.
enum TopBarGeometry {
    /// Default position when nothing is saved: horizontally centered
    /// along the top edge of `visible`.
    static func defaultOrigin(
        size: CGSize,
        visible: CGRect
    ) -> CGPoint {
        CGPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height)
    }

    /// Clamps an origin so the whole window stays inside `visible`.
    static func clampedOrigin(
        _ origin: CGPoint,
        size: CGSize,
        visible: CGRect
    ) -> CGPoint {
        let x = min(
            max(origin.x, visible.minX),
            max(visible.minX, visible.maxX - size.width)
        )
        let y = min(
            max(origin.y, visible.minY),
            max(visible.minY, visible.maxY - size.height)
        )
        return CGPoint(x: x, y: y)
    }
}