import Foundation

/// Persisted origin of a bar-placement window (top or side), in AppKit
/// global screen coordinates. Restored on launch and clamped to the
/// screen it lands on, so a stale position (external display unplugged)
/// can never strand the window off screen.
struct BarWindowPosition: Codable, Equatable, Sendable {
    var x: Double
    var y: Double
}

/// Pure placement math for the bar windows.
enum BarGeometry {
    /// Default position for the top bar when nothing is saved:
    /// horizontally centered along the top edge of `visible`.
    static func defaultTopOrigin(
        size: CGSize,
        visible: CGRect
    ) -> CGPoint {
        CGPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height)
    }

    /// Default position for the side bar when nothing is saved:
    /// flush against the right edge, vertically centered.
    static func defaultSideOrigin(
        size: CGSize,
        visible: CGRect
    ) -> CGPoint {
        CGPoint(
            x: visible.maxX - size.width,
            y: visible.midY - size.height / 2
        )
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

    /// Clamps a bar's long-dimension length between a floor and a
    /// ceiling. A floor above the ceiling collapses to the floor, so the
    /// result is always a usable length.
    static func clampedLength(
        _ length: CGFloat,
        minimum: CGFloat,
        maximum: CGFloat
    ) -> CGFloat {
        min(max(length, minimum), max(minimum, maximum))
    }

    /// The origin x that keeps a window attached to the screen edge it
    /// is flush against while its width changes: flush-right windows
    /// keep their right edge (growing inward), every other window keeps
    /// its origin.
    static func fixedEdgeOriginX(
        currentOriginX: CGFloat,
        currentWidth: CGFloat,
        newWidth: CGFloat,
        isFlushRight: Bool
    ) -> CGFloat {
        isFlushRight
            ? currentOriginX + currentWidth - newWidth
            : currentOriginX
    }
}