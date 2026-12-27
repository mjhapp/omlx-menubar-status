import SwiftUI

/// SSD prefix-cache footprint: hit-rate badge, size against its budget,
/// cached tokens, and file count.
struct CacheCard: View {
    let cacheEfficiency: Double?
    let cache: SSDCacheUsage
    let metrics: CacheBarMetrics
    let cachedTokens: Int?

    var body: some View {
        MetricCard(
            title: "KV Cache",
            badge: badge,
            badgeTint: DashboardTheme.cacheGreen,
            badgeStyle: cache.isUnavailable ? .soft : .solid,
            badgeContainer: DashboardTheme.cacheContainer
        ) {
            VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
                if cache.isUnavailable {
                    CardMetricRow(label: "SSD cache", value: "unavailable")
                    Spacer(minLength: 0)
                } else {
                    CardFigurePair(
                        value: cache.totalBytes.map(StatusFormat.bytes) ?? "—",
                        caption: budgetCaption
                    )
                    if let fill = metrics.fillFraction {
                        TrackBar(fraction: fill, tint: DashboardTheme.cacheGreen)
                            .accessibilityLabel("Cache budget used")
                    }
                    Spacer(minLength: 0)
                    Divider()
                    if let cachedTokens {
                        CardMetricRow(
                            label: "Cached tokens",
                            value: StatusFormat.tokens(cachedTokens)
                        )
                    }
                    if let files = cache.totalFiles {
                        CardMetricRow(label: "Cache files", value: StatusFormat.tokens(files))
                    }
                }
            }
        }
    }

    private var badge: String? {
        if cache.isUnavailable { return "Unavailable" }
        return cacheEfficiency.map { "\(StatusFormat.percent($0)) hit" }
    }

    private var budgetCaption: String? {
        guard let budget = cache.diskMaxBytes, budget > 0 else { return nil }
        return "of \(StatusFormat.bytes(budget))"
    }
}

#if DEBUG
#Preview("Memory + cache cards") {
    let memory = MemoryUsage(
        usedBytes: 29_980_000_000,
        maxBytes: 51_570_000_000,
        pressureLevel: "ok",
        softBytes: 46_400_000_000,
        hardBytes: 48_990_000_000
    )
    let cache = SSDCacheUsage(
        totalBytes: 203_840_000_000,
        totalFiles: 2_782,
        diskMaxBytes: 289_690_000_000,
        isUnavailable: false
    )
    return HStack(spacing: DashboardTheme.spaceXS) {
        MemoryCard(memory: memory, metrics: MemoryBarMetrics(memory: memory))
        CacheCard(
            cacheEfficiency: 97.7,
            cache: cache,
            metrics: CacheBarMetrics(cache: cache),
            cachedTokens: 220_210_000
        )
    }
    .padding()
    .frame(width: 456)
    .preferredColorScheme(.light)
}

#endif