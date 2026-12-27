import AppKit
import Testing
@testable import OMLXMenubarStatus

@Suite("Placement state")
@MainActor
struct PlacementStateTests {
    @Test func startsInMenubarPlacement() {
        #expect(PlacementState().placement == .menuBar)
    }

    @Test func reflectsSelections() {
        let state = PlacementState()
        state.placement = .floating
        #expect(state.placement == .floating)
        state.placement = .menuBar
        #expect(state.placement == .menuBar)
    }
}

@Suite("Dashboard window chrome")
@MainActor
struct DashboardWindowTests {
    @Test func windowFloatsAndStaysVisibleOnDeactivate() {
        let window = DashboardWindow.make()
        #expect(window.level == .floating)
        #expect(!window.hidesOnDeactivate)
        #expect(window.isMovableByWindowBackground)
    }

    @Test func titlebarStripIsInvisible() {
        let window = DashboardWindow.make()
        #expect(window.titlebarAppearsTransparent)
        #expect(window.titleVisibility == .hidden)
        // The standard window buttons only exist once the window is on
        // screen, so hiding is exercised via `hideTrafficLights` — this
        // asserts it is safe to call pre-display.
        DashboardWindow.hideTrafficLights(of: window)
    }

    @Test func titlebarHeightIsPositive() {
        let window = DashboardWindow.make()
        #expect(DashboardWindow.titlebarHeight(of: window) > 0)
    }
}

@Suite("Panel resize geometry")
struct PanelGeometryTests {
    @Test func growthMovesOriginDownToKeepTopFixed() {
        // Window at y=200, height 300 → top edge 500. Growing to 400
        // must put the origin at 100.
        #expect(
            PanelGeometry.fixedTopOriginY(
                currentOriginY: 200,
                currentHeight: 300,
                newHeight: 400
            ) == 100
        )
    }

    @Test func shrinkMovesOriginUpToKeepTopFixed() {
        #expect(
            PanelGeometry.fixedTopOriginY(
                currentOriginY: 100,
                currentHeight: 400,
                newHeight: 300
            ) == 200
        )
    }

    @Test func unchangedHeightKeepsOrigin() {
        #expect(
            PanelGeometry.fixedTopOriginY(
                currentOriginY: 42,
                currentHeight: 300,
                newHeight: 300
            ) == 42
        )
    }

    @Test func worksAfterDrag() {
        // Dragged anywhere on screen the invariant holds: same top edge.
        let originY: CGFloat = 1234.5
        let height: CGFloat = 350
        let top = originY + height
        let newOrigin = PanelGeometry.fixedTopOriginY(
            currentOriginY: originY,
            currentHeight: height,
            newHeight: 480
        )
        #expect(newOrigin + 480 == top)
    }
}

@Suite("Popover dismissal geometry")
struct PopoverDismissalTests {
    private static let panel = NSRect(x: 100, y: 100, width: 480, height: 300)
    private static let button = NSRect(x: 900, y: 1000, width: 30, height: 22)

    @Test func clickInsidePanelDoesNotClose() {
        #expect(
            !PopoverDismissal.shouldClose(
                point: NSPoint(x: 200, y: 200),
                panelFrame: Self.panel,
                buttonFrame: Self.button
            )
        )
    }

    @Test func clickOnStatusButtonDoesNotClose() {
        #expect(
            !PopoverDismissal.shouldClose(
                point: NSPoint(x: 910, y: 1010),
                panelFrame: Self.panel,
                buttonFrame: Self.button
            )
        )
    }

    @Test func clickOutsideBothCloses() {
        #expect(
            PopoverDismissal.shouldClose(
                point: NSPoint(x: 500, y: 500),
                panelFrame: Self.panel,
                buttonFrame: Self.button
            )
        )
    }

    @Test func missingButtonFrameStillClosesOutside() {
        #expect(
            PopoverDismissal.shouldClose(
                point: NSPoint(x: 0, y: 0),
                panelFrame: Self.panel,
                buttonFrame: nil
            )
        )
    }
}