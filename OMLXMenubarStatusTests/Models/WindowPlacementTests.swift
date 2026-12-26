import AppKit
import Foundation
import Testing

@testable import OMLXMenubarStatus

struct WindowPlacementTests {
    @Test("Every placement is selectable")
    func availability() {
        for placement in WindowPlacement.allCases {
            #expect(placement.isAvailable)
        }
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