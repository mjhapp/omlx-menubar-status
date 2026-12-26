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
                value: memoryValue(metrics)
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
    private func metric(_ label: String, value: String?) -> some View {
        HStack(spacing: 4) {
            Text("\(label):")
                .foregroundStyle(.secondary)
            Text(value ?? "—")
                .foregroundStyle(.primary)
        }
        .font(.caption)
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

/// Compact server chip for the top bar: status dot, name, and live rate.
private struct ServerPill: View {
    let entry: ServerFleetEntry

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(entry.isReachable ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(entry.displayName)
                .lineLimit(1)
                .truncationMode(.middle)
            if let rate = entry.liveGenerationRate {
                Text(StatusFormat.tokensPerSecond(rate))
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
        if let rate = entry.liveGenerationRate {
            parts.append("\(StatusFormat.tokensPerSecond(rate)) tokens per second")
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
#endif