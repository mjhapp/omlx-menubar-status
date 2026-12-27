import CoreGraphics

/// Distributes ordered items of measured widths across consecutive rows
/// of a fixed length.
///
/// The bar content is one ordered item list (the header leads it), and
/// rows hold consecutive items so reading order survives wrapping. When
/// the requested row count can hold everything, items split into rows
/// balanced as evenly as possible — the partition with the smallest
/// widest row, filling earlier rows first on ties — so no row is a stub.
/// When it cannot, rows pack greedily (each taking the most it can) and
/// only the last row overflows.
enum BarRowLayout {
    /// The item indices of each row, in order. Always `min(rowCount,
    /// itemWidths.count)` groups or fewer; empty only for no items.
    static func rows(
        itemWidths: [CGFloat],
        spacing: CGFloat,
        rowLength: CGFloat,
        rowCount: Int
    ) -> [[Int]] {
        let count = itemWidths.count
        guard count > 0 else { return [] }
        let groups = min(max(rowCount, 1), count)
        if groups == 1 { return [Array(0..<count)] }

        let balanced = balancedSplit(
            itemWidths,
            spacing: spacing,
            groups: groups
        )
        if balanced.allSatisfy({
            rowWidth(of: $0, in: itemWidths, spacing: spacing) <= rowLength
        }) {
            return balanced.map { Array($0) }
        }
        return greedySplit(
            itemWidths,
            spacing: spacing,
            rowLength: rowLength,
            groups: groups
        ).map { Array($0) }
    }

    /// The width a group of item widths occupies, including the spacing
    /// between adjacent items.
    static func rowWidth(
        _ widths: [CGFloat],
        spacing: CGFloat
    ) -> CGFloat {
        guard !widths.isEmpty else { return 0 }
        return widths.reduce(0, +) + spacing * CGFloat(widths.count - 1)
    }

    private static func rowWidth(
        of range: Range<Int>,
        in itemWidths: [CGFloat],
        spacing: CGFloat
    ) -> CGFloat {
        rowWidth(
            Array(itemWidths[range]),
            spacing: spacing
        )
    }

    /// The partition into `groups` consecutive, non-empty ranges with
    /// the smallest widest row (dynamic programming over prefix sums);
    /// ties fill the earliest row as full as possible.
    private static func balancedSplit(
        _ itemWidths: [CGFloat],
        spacing: CGFloat,
        groups: Int
    ) -> [Range<Int>] {
        let count = itemWidths.count
        var prefix = [CGFloat](repeating: 0, count: count + 1)
        for index in 0..<count {
            prefix[index + 1] = prefix[index] + itemWidths[index]
        }
        func width(_ range: Range<Int>) -> CGFloat {
            prefix[range.upperBound] - prefix[range.lowerBound]
                + spacing * CGFloat(range.count - 1)
        }

        // dp[groups][start]: smallest widest row for splitting
        // itemWidths[start...] into `groups` non-empty ranges.
        var dp = Array(
            repeating: Array(
                repeating: CGFloat.greatestFiniteMagnitude,
                count: count + 1
            ),
            count: groups + 1
        )
        var choice = Array(
            repeating: Array(repeating: -1, count: count + 1),
            count: groups + 1
        )
        for start in 0...count {
            dp[1][start] = width(start..<count)
        }
        for groupCount in 2...groups {
            for start in stride(from: count - groupCount, through: 0, by: -1) {
                // The first range ends at `end`; the rest needs
                // groupCount - 1 more non-empty ranges after it.
                for end in (start + 1)...(count - groupCount + 1) {
                    let candidate = max(
                        width(start..<end),
                        dp[groupCount - 1][end]
                    )
                    // `<=` keeps the largest `end` among ties, filling
                    // the earliest row first.
                    if candidate <= dp[groupCount][start] {
                        dp[groupCount][start] = candidate
                        choice[groupCount][start] = end
                    }
                }
            }
        }

        var ranges: [Range<Int>] = []
        var start = 0
        for groupCount in stride(from: groups, through: 2, by: -1) {
            let end = choice[groupCount][start]
            ranges.append(start..<end)
            start = end
        }
        ranges.append(start..<count)
        return ranges
    }

    /// Packs items into at most `groups` consecutive ranges, each taking
    /// the most that fits in `rowLength`. The last row absorbs whatever
    /// remains and may overflow — the only row allowed to.
    private static func greedySplit(
        _ itemWidths: [CGFloat],
        spacing: CGFloat,
        rowLength: CGFloat,
        groups: Int
    ) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var start = 0
        var currentWidth: CGFloat = 0
        var itemsInRow = 0
        for index in itemWidths.indices {
            let extra = itemsInRow == 0
                ? itemWidths[index]
                : spacing + itemWidths[index]
            // Close the row when the item does not fit and closing still
            // leaves at least one row for what remains. The first item
            // of a row always joins it, so a single oversized item
            // overflows on its own row.
            if itemsInRow > 0,
               currentWidth + extra > rowLength,
               ranges.count + 1 < groups
            {
                ranges.append(start..<index)
                start = index
                currentWidth = itemWidths[index]
                itemsInRow = 1
            } else {
                currentWidth += extra
                itemsInRow += 1
            }
        }
        ranges.append(start..<itemWidths.count)
        return ranges
    }
}