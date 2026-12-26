import SwiftUI

/// The single-line readout shown in the top-placement bar: the placement
/// picker, the selected server's metrics, and compact server pills.
///
/// Fixed size and no dismiss affordance — the only way out is the
/// segmented control. Every metric degrades to "—" so the bar renders
/// identically offline.
struct TopBarContent: View {
    let coordinator: FleetCoordinator
    /// Observable mirror of the user's window placement.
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

            serverPills
        }
        .padding(.horizontal, DashboardTheme.spaceS)
        .frame(height: 36)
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

/// Compact server chip for the top bar: status dot, name, and rate.
/// Reachable servers always show a rate — `0.0` while idle — with the
/// text reserving the width of `999.9` so the pill never resizes as
/// rates climb from idle to busy.
private struct ServerPill: View {
    /// Widest rate the reserved width must cover; bursts past it grow
    /// the pill by the digit width rather than reserving more.
    private static let placeholderRate = "999.9"

    let entry: ServerFleetEntry

    private var rateText: String? {
        entry.isReachable
            ? StatusFormat.tokensPerSecond(entry.liveGenerationRate ?? 0)
            : nil
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(entry.isReachable ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(entry.displayName)
                .lineLimit(1)
                .truncationMode(.middle)
            if let rateText {
                // The hidden placeholder reserves the width of the
                // widest expected rate; the live value right-aligns
                // inside it.
                ZStack(alignment: .trailing) {
                    Text(Self.placeholderRate).hidden()
                    Text(rateText)
                }
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .font(.caption.weight(.medium))
        .fontDesign(.monospaced)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.quaternary.opacity(0.5), in: .capsule)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        var parts = [entry.displayName]
        parts.append(entry.isReachable ? "reachable" : "unreachable")
        if let rateText {
            parts.append("\(rateText) tokens per second")
        }
        return parts.joined(separator: ", ")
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