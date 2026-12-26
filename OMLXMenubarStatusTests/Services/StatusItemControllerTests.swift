import AppKit
import Testing
@testable import OMLXMenubarStatus

@Suite("Pin state")
struct PinStateTests {
    @Test func startsUnpinned() {
        #expect(!PinState().isPinned)
    }

    @Test func reflectsToggles() {
        let state = PinState()
        state.isPinned = true
        #expect(state.isPinned)
        state.isPinned = false
        #expect(!state.isPinned)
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