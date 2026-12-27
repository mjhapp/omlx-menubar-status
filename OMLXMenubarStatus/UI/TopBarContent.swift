import SwiftUI
import AppKit

/// The single-line readout shown in the top-placement bar: the placement
/// picker, the selected server's metrics, and compact server pills.
///
/// No dismiss affordance — the only way out is the segmented control.
/// Dragging the display area (everything but the picker, which keeps
/// exclusive claim over its own region) reports incremental translation
/// along the content's long axis, which the controller turns into a
/// clamped window resize; the horizontal padding ring still moves the
/// window. Every metric degrades to "—" so the bar renders identically
/// offline.
struct TopBarContent: View {
    let coordinator: FleetCoordinator
    /// Observable mirror of the user's window placement.
    var placementState: PlacementState = PlacementState()
    var onPlacementChange: (WindowPlacement) -> Void = { _ in }
    /// Reports the cumulative translation along the content's long axis
    /// during a display-area drag; nil disables the resize gesture.
    var onResizeChanged: ((CGFloat) -> Void)? = nil
    /// Fires when a resize drag ends so the controller can reset its
    /// per-drag state.
    var onResizeEnded: (() -> Void)? = nil
    /// Cursor shown while hovering the resizable region; each placement
    /// orients it for its own screen-space drag direction (the side
    /// bar's content is rotated a quarter turn).
    var resizeCursor: NSCursor = .resizeLeftRight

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

            resizableDisplayArea
        }
        .padding(.horizontal, DashboardTheme.spaceS)
        .frame(height: 36)
        .fixedSize()
    }

    /// Metrics, divider, and server pills — the display-only region that
    /// doubles as the resize grab surface. The content shape makes the
    /// gaps between pills part of the region, so the drag works anywhere
    /// along the bar but never starts on the placement picker.
    private var resizableDisplayArea: some View {
        HStack(spacing: DashboardTheme.spaceS) {
            metricsLine

            Divider()

            serverPills
        }
        .fixedSize()
        .contentShape(Rectangle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active: resizeCursor.set()
            case .ended: NSCursor.arrow.set()
            }
        }
        .gesture(resizeGesture)
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                onResizeChanged?(value.translation.width)
            }
            .onEnded { _ in
                onResizeEnded?()
            }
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

    // MARK: - Server pills

    private var serverPills: some View {
        HStack(spacing: DashboardTheme.spaceXS) {
            ForEach(coordinator.fleetEntries) { entry in
                ServerPill(entry: entry)
            }
        }
        .fixedSize()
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

#Preview("Side bar — rotated clockwise") {
    TopBarContent(coordinator: PreviewFleets.busy)
        .frame(width: 760, height: 36)
        .fixedSize()
        .rotationEffect(.degrees(90))
        .frame(width: 36, height: 760)
        .background(.black.opacity(0.85))
        .preferredColorScheme(.dark)
}
#endif