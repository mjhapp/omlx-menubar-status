import Foundation
import CoreGraphics
import Testing

@testable import OMLXMenubarStatus

struct BarRowLayoutTests {
    private let spacing: CGFloat = 12

    private func widths(_ values: [CGFloat]) -> [CGFloat] { values }

    @Test("No items produce no rows")
    func emptyItems() {
        #expect(
            BarRowLayout.rows(
                itemWidths: [],
                spacing: spacing,
                rowLength: 500,
                rowCount: 3
            ).isEmpty
        )
    }

    @Test("Requesting one row keeps everything in a single row")
    func singleRowRequest() {
        let rows = BarRowLayout.rows(
            itemWidths: widths([100, 100]),
            spacing: spacing,
            rowLength: 500,
            rowCount: 1
        )
        #expect(rows == [[0, 1]])
    }

    @Test("Row count caps at the item count")
    func rowCountCapsAtItems() {
        let rows = BarRowLayout.rows(
            itemWidths: widths([100, 100]),
            spacing: spacing,
            rowLength: 500,
            rowCount: 5
        )
        #expect(rows == [[0], [1]])
    }

    @Test("Everything that fits stays balanced, not greedy")
    func balancedWhenEverythingFits() {
        // Four 100-wide items with 12 spacing: a 226 row fits two, so
        // greedy would give 3 + 1. Balancing must give 2 + 2.
        let rows = BarRowLayout.rows(
            itemWidths: widths([100, 100, 100, 100]),
            spacing: spacing,
            rowLength: 212,
            rowCount: 2
        )
        #expect(rows == [[0, 1], [2, 3]])
    }

    @Test("Odd counts balance 3 + 2, earliest row first")
    func oddBalancePrefersFillingEarliestRow() {
        let rows = BarRowLayout.rows(
            itemWidths: widths([50, 50, 50, 50, 50]),
            spacing: 0,
            rowLength: 200,
            rowCount: 2
        )
        #expect(rows == [[0, 1, 2], [3, 4]])
    }

    @Test("Uneven widths balance by minimizing the widest row")
    func unevenWidthsBalanceByWidestRow() {
        // [100, 20, 20, 20] with 12 spacing: splitting as [100] +
        // [20, 20, 20] gives rows 100 and 84 wide; every other split
        // has a row at least 132 wide, so balancing splits there.
        let rows = BarRowLayout.rows(
            itemWidths: widths([100, 20, 20, 20]),
            spacing: spacing,
            rowLength: 500,
            rowCount: 2
        )
        #expect(rows == [[0], [1, 2, 3]])
    }

    @Test("Overflow packs greedily and only the last row overflows")
    func overflowOnlyOnLastRow() {
        // Six 100-wide items, 12 spacing, row 212 fits two per row; two
        // rows cannot hold six, so row one takes two and row two takes
        // the remaining four (overflowing).
        let rows = BarRowLayout.rows(
            itemWidths: widths([100, 100, 100, 100, 100, 100]),
            spacing: spacing,
            rowLength: 212,
            rowCount: 2
        )
        #expect(rows == [[0, 1], [2, 3, 4, 5]])
        let firstRowWidth = BarRowLayout.rowWidth(
            widths([100, 100]),
            spacing: spacing
        )
        #expect(firstRowWidth <= 212)
        let lastRowWidth = BarRowLayout.rowWidth(
            widths([100, 100, 100, 100]),
            spacing: spacing
        )
        #expect(lastRowWidth > 212)
    }

    @Test("A single oversized item gets its own overflowing row")
    func oversizedItemOwnsRow() {
        let rows = BarRowLayout.rows(
            itemWidths: widths([900, 50, 50]),
            spacing: spacing,
            rowLength: 212,
            rowCount: 2
        )
        #expect(rows.first?.first == 0)
        #expect(
            BarRowLayout.rowWidth([900], spacing: spacing) > 212
        )
    }

    @Test("Row width includes inter-item spacing")
    func rowWidthCountsSpacing() {
        #expect(BarRowLayout.rowWidth([100, 100, 100], spacing: 12) == 324)
        #expect(BarRowLayout.rowWidth([100], spacing: 12) == 100)
        #expect(BarRowLayout.rowWidth([], spacing: 12) == 0)
    }

    @Test("Rows stay contiguous and cover every item in order")
    func rowsAreContiguousAndComplete() {
        let items = widths(
            (1...9).map { CGFloat(30 + ($0 * 17) % 90) }
        )
        let rows = BarRowLayout.rows(
            itemWidths: items,
            spacing: spacing,
            rowLength: 260,
            rowCount: 3
        )
        let flattened = rows.flatMap { $0 }
        #expect(flattened == Array(0..<items.count))
        for row in rows {
            #expect(row == Array(row.first!...(row.last!)))
        }
    }
}