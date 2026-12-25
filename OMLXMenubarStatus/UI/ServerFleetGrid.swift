import SwiftUI

/// Fleet grid: one card per configured server showing a status dot, name,
/// and the live generation rate. Renders a single card today; the grid
/// grows to however many servers are configured (1–10) in Phase 2.
struct ServerFleetGrid: View {
    let entries: [ServerFleetEntry]

    private static let columns = [
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            Text("Servers")
                .font(.subheadline.weight(.semibold))
            LazyVGrid(columns: Self.columns, spacing: DashboardTheme.spaceXS) {
                ForEach(entries) { entry in
                    ServerFleetCard(entry: entry)
                }
            }
        }
    }
}

/// One server in the fleet grid.
private struct ServerFleetCard: View {
    let entry: ServerFleetEntry

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(entry.isReachable ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(entry.displayName)
                .font(.caption.weight(.medium))
                .fontDesign(.monospaced)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            if let rate = entry.liveGenerationRate {
                Text("\(StatusFormat.tokensPerSecond(rate)) tok/s")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, DashboardTheme.spaceXS)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerSmall)
                .fill(.quaternary.opacity(0.25))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerSmall)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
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
#Preview("Fleet — one server") {
    ServerFleetGrid(
        entries: ServerFleet.entries(
            endpointURL: URL(string: "http://xcalibur:8000"),
            phase: .online,
            liveGenerationRate: 84.2
        )
    )
    .padding(12)
    .frame(width: 380)
    .preferredColorScheme(.dark)
}

#Preview("Fleet — multiple servers") {
    ServerFleetGrid(
        entries: [
            ServerFleetEntry(
                id: "a", displayName: "xcalibur", liveGenerationRate: 84.2,
                isReachable: true
            ),
            ServerFleetEntry(
                id: "b", displayName: "mac-mini-01", liveGenerationRate: nil,
                isReachable: true
            ),
            ServerFleetEntry(
                id: "c", displayName: "localhost (local)", liveGenerationRate: 12.0,
                isReachable: true
            ),
            ServerFleetEntry(
                id: "d", displayName: "studio-02", liveGenerationRate: nil,
                isReachable: false
            ),
        ]
    )
    .padding(12)
    .frame(width: 380)
    .preferredColorScheme(.dark)
}
#endif