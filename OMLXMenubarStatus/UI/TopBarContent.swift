import SwiftUI
import AppKit

/// The readout shown in the top-placement bar: the placement picker, the
/// selected server's metrics, and compact server pills wrapped across as
/// many rows as the user sized the bar to.
///
/// No dismiss affordance — the only way out is the segmented control.
/// The window's length always hugs its content; the only resize
/// interaction is dragging the thin strip along the bottom edge, which
/// adds or removes `rowPitch`-tall rows (the controller converts the
/// translation); the horizontal padding ring still moves the window.
/// Every metric degrades to "—" so the bar renders identically offline.
struct TopBarContent: View {
    /// One bar row's share of the bar's short dimension: the pill capsule
    /// plus a few points of breathing room. The window's height (top bar)
    /// or width (side bar) is the row count times this pitch, and the
    /// row-drag converts its translation in the same steps.
    static let rowPitch: CGFloat = 28

    let coordinator: FleetCoordinator
    /// Observable mirror of the user's window placement.
    var placementState: PlacementState = PlacementState()
    var onPlacementChange: (WindowPlacement) -> Void = { _ in }
    /// Server IDs grouped per bar row, in display order; the controller
    /// computes the grouping from measured pill widths and the user's
    /// row count. The pills themselves read live from the coordinator,
    /// so rates update without the grouping (or the root view) changing.
    /// Nil falls back to a single row (previews).
    var pillRowIDs: [[String]]? = nil
    /// Fires on every event of an in-flight bottom-edge drag with the
    /// gesture's local translation; nil disables the row-count gesture
    /// and hides the strip.
    var onRowsChanged: ((CGFloat) -> Void)? = nil
    /// Fires when a row-count drag ends.
    var onRowsEnded: (() -> Void)? = nil
    /// Fires when the pointer enters (true) or leaves (false) the
    /// bottom-edge strip, so the window can stop treating a press there
    /// as a window move.
    var onRowStripHover: ((Bool) -> Void)? = nil
    /// Cursor shown while hovering the bottom-edge strip, oriented for
    /// the placement's screen-space drag direction.
    var rowsCursor: NSCursor = .resizeUpDown

    /// The live entries for each row.
    private var rows: [[ServerFleetEntry]] {
        let entries = coordinator.fleetEntries
        guard let pillRowIDs else { return [entries.filter(\.showsInBars)] }
        let byID = Dictionary(
            entries.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return pillRowIDs.map { row in row.compactMap { byID[$0] } }
    }

    var body: some View {
        let rows = rows
        let rowCount = max(rows.count, 1)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<rowCount, id: \.self) { rowIndex in
                barRow(
                    rowIndex,
                    pills: rowIndex < rows.count ? rows[rowIndex] : []
                )
            }
        }
        .overlay(alignment: .bottom) {
            if onRowsChanged != nil {
                rowResizeStrip
            }
        }
        .padding(.horizontal, DashboardTheme.spaceS)
        .frame(height: CGFloat(rowCount) * Self.rowPitch)
        .fixedSize()
    }

    /// One row: the picker-and-metrics header leads the first row;
    /// every row carries its slice of the server pills.
    private func barRow(
        _ rowIndex: Int,
        pills: [ServerFleetEntry]
    ) -> some View {
        HStack(spacing: DashboardTheme.spaceS) {
            if rowIndex == 0 {
                TopBarHeader(
                    coordinator: coordinator,
                    placementState: placementState,
                    onPlacementChange: onPlacementChange
                )
            }
            ForEach(pills) { entry in
                ServerPill(entry: entry)
            }
        }
        .frame(
            height: Self.rowPitch,
            alignment: .leading
        )
    }

    /// The bottom-edge grab surface: a visible grip centered on an
    /// invisible 8pt-tall strip that brightens on hover. Dragging it
    /// adds or removes rows in `rowPitch` steps (the controller
    /// converts the translation).
    private var rowResizeStrip: some View {
        ZStack {
            Color.clear
            gripHandle
        }
        .frame(height: 8)
        .contentShape(Rectangle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active:
                rowsCursor.set()
                if !stripHovering {
                    stripHovering = true
                    onRowStripHover?(true)
                }
            case .ended:
                NSCursor.arrow.set()
                stripHovering = false
                onRowStripHover?(false)
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    onRowsChanged?(value.translation.height)
                }
                .onEnded { _ in
                    onRowsEnded?()
                }
        )
    }

    /// The little capsule that says "grab me"; quiet at rest, brighter
    /// under the pointer.
    @State private var stripHovering = false

    private var gripHandle: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(.secondary.opacity(stripHovering ? 0.9 : 0.4))
            .frame(width: 44, height: 3)
            .accessibilityHidden(true)
    }
}

/// The interactive part of a bar's first row: the placement picker
/// followed by the selected server's metrics.
struct TopBarHeader: View {
    let coordinator: FleetCoordinator
    var placementState: PlacementState = PlacementState()
    var onPlacementChange: (WindowPlacement) -> Void = { _ in }

    var body: some View {
        HStack(spacing: DashboardTheme.spaceS) {
            PlacementPicker(
                selection: placementState.placement,
                onSelect: { placement in
                    // The controller owns placementState and applies the
                    // window transition; writing here would make its
                    // change guard see no-op.
                    onPlacementChange(placement)
                }
            )
            .accessibilityLabel("Window placement")

            metricsLine

            Divider()
        }
        .fixedSize()
    }

    // MARK: - Metrics

    private var metricsLine: some View {
        let metrics = TopBarMetrics.make(
            snapshot: coordinator.selectedMonitor.snapshot
        )
        return HStack(spacing: DashboardTheme.spaceS) {
            metric("Avg", value: metrics.averageGenerationRate)
            metric(
                "Mem",
                value: memoryValue(metrics),
                tint: MemoryPressureTint.numberTint(metrics.pressureLevel)
            )
            metric("Cache Hit", value: metrics.cacheHit)
        }
        .fixedSize()
    }

    private func memoryValue(_ metrics: TopBarMetrics) -> String? {
        guard let used = metrics.memoryUsed else { return nil }
        guard let percent = metrics.memoryPercent else { return used }
        return "\(used) (\(percent) %)"
    }

    /// One "Label: value" pair; "—" keeps the column stable offline.
    /// The label stays quiet and subordinate while the value reads bold;
    /// `tint` overrides the value color (used for memory pressure).
    private func metric(
        _ label: String,
        value: String?,
        tint: Color = .primary
    ) -> some View {
        HStack(spacing: 4) {
            Text("\(label):")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value ?? "—")
                .font(.callout.weight(.semibold))
                .foregroundStyle(tint)
        }
        .monospacedDigit()
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value ?? "unavailable")")
    }
}

#if DEBUG
#Preview("Top bar — online") {
    TopBarContent(coordinator: PreviewFleets.single)
        .padding(6)
        .background(.black.opacity(0.85))
        .preferredColorScheme(.dark)
}

#Preview("Top bar — busy fleet") {
    TopBarContent(coordinator: PreviewFleets.busy)
        .padding(6)
        .background(.black.opacity(0.85))
        .preferredColorScheme(.dark)
}

#Preview("Top bar — offline") {
    TopBarContent(coordinator: PreviewFleets.offline)
        .padding(6)
        .background(.black.opacity(0.85))
        .preferredColorScheme(.dark)
}

#Preview("Top bar — balanced rows") {
    @Previewable var ids = PreviewFleets.busy.fleetEntries.map(\.id)
    TopBarContent(
        coordinator: PreviewFleets.busy,
        pillRowIDs: [
            Array(ids.prefix(2)),
            Array(ids.dropFirst(2).prefix(2)),
            Array(ids.dropFirst(4)),
        ]
    )
    .padding(6)
    .background(.black.opacity(0.85))
    .preferredColorScheme(.dark)
}

#Preview("Top bar — condensed (pills hidden from bars)") {
    TopBarContent(
        coordinator: PreviewFleets.busy,
        pillRowIDs: [[]]
    )
    .padding(6)
    .background(.black.opacity(0.85))
    .preferredColorScheme(.dark)
}

#Preview("Side bar — rotated clockwise") {
    TopBarContent(coordinator: PreviewFleets.busy)
        .frame(width: 760, height: TopBarContent.rowPitch)
        .fixedSize()
        .rotationEffect(.degrees(90))
        .frame(width: TopBarContent.rowPitch, height: 760)
        .background(.black.opacity(0.85))
        .preferredColorScheme(.dark)
}
#endif