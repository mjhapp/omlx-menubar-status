import Foundation
import CoreGraphics
import Testing

@testable import OMLXMenubarStatus

struct BarGeometryTests {
    private let visible = CGRect(x: 0, y: 38, width: 1_728, height: 1_393)
    private let size = CGSize(width: 760, height: 36)

    @Test("The top bar's default origin centers it along the top edge")
    func defaultTopOriginIsCentered() {
        let origin = BarGeometry.defaultTopOrigin(size: size, visible: visible)
        #expect(origin.x == visible.midX - size.width / 2)
        #expect(origin.y == visible.maxY - size.height)
    }

    @Test("The side bar's default origin hugs the right edge, vertically centered")
    func defaultSideOriginIsRightAndCentered() {
        let sideSize = CGSize(width: 36, height: 760)
        let origin = BarGeometry.defaultSideOrigin(
            size: sideSize,
            visible: visible
        )
        #expect(origin.x == visible.maxX - sideSize.width)
        #expect(origin.y == visible.midY - sideSize.height / 2)
    }

    @Test("Clamping keeps the whole window inside the visible frame")
    func clampKeepsWindowInside() {
        let clamped = BarGeometry.clampedOrigin(
            CGPoint(x: -100, y: -500),
            size: size,
            visible: visible
        )
        #expect(clamped == CGPoint(x: visible.minX, y: visible.minY))

        let offRight = BarGeometry.clampedOrigin(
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
            BarGeometry.clampedOrigin(
                inside,
                size: size,
                visible: visible
            ) == inside
        )
    }

    @Test("A window wider than the screen clamps to the left edge")
    func oversizedWindowClamps() {
        let clamped = BarGeometry.clampedOrigin(
            CGPoint(x: 900, y: 900),
            size: CGSize(width: 5_000, height: 36),
            visible: visible
        )
        #expect(clamped.x == visible.minX)
    }

    @Test("A length inside the bounds is untouched")
    func lengthInsideBoundsUnchanged() {
        let length = BarGeometry.clampedLength(900, minimum: 400, maximum: 1_400)
        #expect(length == 900)
    }

    @Test("A too-short length lifts to the floor")
    func shortLengthLiftsToFloor() {
        let length = BarGeometry.clampedLength(120, minimum: 400, maximum: 1_400)
        #expect(length == 400)
    }

    @Test("An overlong length caps at the ceiling")
    func longLengthCapsAtCeiling() {
        let length = BarGeometry.clampedLength(5_000, minimum: 400, maximum: 1_400)
        #expect(length == 1_400)
    }

    @Test("A floor above the ceiling collapses to the floor")
    func invertedBoundsCollapseToFloor() {
        let length = BarGeometry.clampedLength(900, minimum: 1_500, maximum: 400)
        #expect(length == 1_500)
    }

    @Test("A flush-right window keeps its right edge while widening")
    func flushRightKeepsRightEdge() {
        // A side bar 36 wide at x = 1_692 (flush against the 1_728-wide
        // screen's right edge) grows to 84 wide: the origin shifts left
        // by the width delta so the right edge stays put.
        let originX = BarGeometry.fixedEdgeOriginX(
            currentOriginX: 1_692,
            currentWidth: 36,
            newWidth: 84,
            isFlushRight: true
        )
        #expect(originX == 1_644)
        // The new right edge lands on the old one: 1_728.
        #expect(originX + 84 == 1_728)
    }

    @Test("A window away from the right edge keeps its origin")
    func notFlushRightKeepsOrigin() {
        let originX = BarGeometry.fixedEdgeOriginX(
            currentOriginX: 800,
            currentWidth: 36,
            newWidth: 84,
            isFlushRight: false
        )
        #expect(originX == 800)
    }

    @Test("A flush-right window narrowing keeps its right edge")
    func flushRightShrinkingKeepsRightEdge() {
        let originX = BarGeometry.fixedEdgeOriginX(
            currentOriginX: 1_644,
            currentWidth: 84,
            newWidth: 36,
            isFlushRight: true
        )
        #expect(originX == 1_692)
    }
}