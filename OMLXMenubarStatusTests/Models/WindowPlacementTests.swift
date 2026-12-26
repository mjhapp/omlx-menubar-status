import AppKit
import Foundation
import Testing

@testable import OMLXMenubarStatus

struct WindowPlacementTests {
    @Test("Only the menubar and floating placements are selectable")
    func availability() {
        #expect(WindowPlacement.menuBar.isAvailable)
        #expect(WindowPlacement.floating.isAvailable)
        #expect(!WindowPlacement.top.isAvailable)
        #expect(!WindowPlacement.side.isAvailable)
    }

    @Test("Every placement has a real SF Symbol and a label")
    func symbolsAndLabels() {
        for placement in WindowPlacement.allCases {
            #expect(
                NSImage(
                    systemSymbolName: placement.symbolName,
                    accessibilityDescription: nil
                ) != nil,
                "Missing SF Symbol: \(placement.symbolName)"
            )
            #expect(!placement.accessibilityLabel.isEmpty)
            #expect(!placement.rawValue.isEmpty)
        }
    }
}