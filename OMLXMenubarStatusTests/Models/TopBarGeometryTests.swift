import Foundation
import CoreGraphics
import Testing

@testable import OMLXMenubarStatus

struct TopBarGeometryTests {
    private let visible = CGRect(x: 0, y: 38, width: 1_728, height: 1_393)
    private let size = CGSize(width: 760, height: 36)

    @Test("The default origin centers the bar along the top edge")
    func defaultOriginIsCentered() {
        let origin = TopBarGeometry.defaultOrigin(size: size, visible: visible)
        #expect(origin.x == visible.midX - size.width / 2)
        #expect(origin.y == visible.maxY - size.height)
    }

    @Test("Clamping keeps the whole window inside the visible frame")
    func clampKeepsWindowInside() {
        let clamped = TopBarGeometry.clampedOrigin(
            CGPoint(x: -100, y: -500),
            size: size,
            visible: visible
        )
        #expect(clamped == CGPoint(x: visible.minX, y: visible.minY))

        let offRight = TopBarGeometry.clampedOrigin(
            CGPoint(x: 5_000, y: 5_000),
            size: size,
            visible: visible
        )
        #expect(offRight.x == visible.maxX - size.width)
        #expect(offRight.y == visible.maxY - size.height)
    }

    @Test("An origin already inside is untouched")
    func insideOriginUnchanged() {
        let inside = CGPoint(x: 400, y: 1_300)
        #expect(
            TopBarGeometry.clampedOrigin(
                inside,
                size: size,
                visible: visible
            ) == inside
        )
    }

    @Test("A window wider than the screen clamps to the left edge")
    func oversizedWindowClamps() {
        let clamped = TopBarGeometry.clampedOrigin(
            CGPoint(x: 900, y: 900),
            size: CGSize(width: 5_000, height: 36),
            visible: visible
        )
        #expect(clamped.x == visible.minX)
    }
}