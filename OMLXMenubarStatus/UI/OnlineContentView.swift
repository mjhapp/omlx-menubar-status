import SwiftUI

/// Live statistics, memory, and per-model activity, shown while connected.
struct OnlineContentView: View {
    let coordinator: FleetCoordinator

    /// The selected server's live state.
    private var monitor: StatusMonitor { coordinator.selectedMonitor }

    private static let dash = "—"

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceS) {
            statsGrid
            if let models = monitor.snapshot?.activity?.models, !models.isEmpty {
                modelsSection(models)
            }
            if !fleet.isEmpty {
                ServerFleetGrid(entries: fleet)
            }
            if let summary = monitor.deviceInfo?.summaryLabel {
                deviceFooter(summary)
            }
        }
    }

    // MARK: - Stats grid

    private static let cardColumns = [
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
    ]

    private var statsGrid: some View {
        let stats = monitor.snapshot?.stats
        let dash = Self.dash
        let memory = monitor.snapshot?.activity?.memory ?? stats?.memory
        return LazyVGrid(columns: Self.cardColumns, spacing: DashboardTheme.spaceXS) {
            ActivityCard(
                requests: stats?.totalRequests.map(StatusFormat.tokens) ?? dash,
                tokensServed: stats?.tokensServed.map(StatusFormat.tokens) ?? dash,
                promptCompletion: Self.tokenPair(
                    stats?.promptTokens, completion: stats?.completionTokens
                ),
                activeWaiting: Self.queueText(
                    active: monitor.snapshot?.activity?.totalActiveRequests
                        ?? stats?.totalActiveRequests,
                    waiting: monitor.snapshot?.activity?.totalWaitingRequests
                        ?? stats?.totalWaitingRequests
                ),
                uptimeBadge: stats?.uptimeSeconds.map(StatusFormat.duration)
            )
            ThroughputCard(
                averagePrefill: stats?.averagePrefillTokensPerSecond
                    .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash,
                averageGeneration: stats?.averageGenerationTokensPerSecond
                    .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash,
                uptime: stats?.uptimeSeconds.map(StatusFormat.duration) ?? dash,
                engineState: "Ready"
            )
            if let memory {
                MemoryCard(memory: memory, metrics: MemoryBarMetrics(memory: memory))
            }
            if let cache = stats?.ssdCache {
                CacheCard(
                    cacheEfficiency: stats?.cacheEfficiency,
                    cache: cache,
                    metrics: CacheBarMetrics(cache: cache),
                    cachedTokens: stats?.cachedTokens
                )
            }
        }
    }

    private static func tokenPair(_ prompt: Int?, completion: Int?) -> String {
        guard let prompt, let completion else { return dash }
        return "\(StatusFormat.tokens(prompt)) / \(StatusFormat.tokens(completion))"
    }

    private static func queueText(active: Int?, waiting: Int?) -> String {
        guard let active, let waiting else { return dash }
        return "\(active) / \(waiting)"
    }

    /// Every configured server, not just the selected one.
    private var fleet: [ServerFleetEntry] {
        coordinator.fleetEntries
    }

    // MARK: - Models

    private func modelsSection(_ models: [ModelActivity]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Models")
                .font(.subheadline.weight(.semibold))
            ForEach(models) { model in
                ModelActivityRow(model: model)
            }
        }
    }

    /// Quiet one-liner describing the server's machine, fetched once.
    private func deviceFooter(_ summary: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "cpu")
                .accessibilityHidden(true)
            Text(summary)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Server hardware: \(summary)")
    }
}

#if DEBUG
#Preview("Online content") {
    OnlineContentView(coordinator: PreviewFleets.busy)
        .padding(12)
        .frame(width: 480)
        .preferredColorScheme(.dark)
}
#endif