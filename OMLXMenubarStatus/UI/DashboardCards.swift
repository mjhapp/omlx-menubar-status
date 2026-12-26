import SwiftUI

/// How a card's trailing badge reads against its tint.
enum CardBadgeStyle {
    /// Tinted mono text with no container.
    case plain
    /// Soft tinted capsule.
    case soft
    /// Opaque container with rounded-square corners (the hit-rate chip).
    case solid
}

/// Bordered card used across the dashboard: uppercase title, optional
/// trailing badge, and a content slot. Content-only — every value is
/// handed in as display text. Cards stretch to fill their grid row so
/// paired cards always share a height.
struct MetricCard<Content: View>: View {
    let title: String
    var badge: String?
    var badgeTint: Color?
    var badgeStyle: CardBadgeStyle = .soft
    var badgeContainer: Color?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        badge: String? = nil,
        badgeTint: Color? = nil,
        badgeStyle: CardBadgeStyle = .soft,
        badgeContainer: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.badge = badge
        self.badgeTint = badgeTint
        self.badgeStyle = badgeStyle
        self.badgeContainer = badgeContainer
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(DashboardTheme.cardTitleFont)
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 6)
                if let badge {
                    badgeLabel(badge)
                }
            }
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(DashboardTheme.cardPadding)
        .cardSurface()
    }

    @ViewBuilder
    private func badgeLabel(_ text: String) -> some View {
        let tint = badgeTint ?? Color.secondary
        let label = Text(text)
            .font(.caption.weight(.medium))
            .monospaced()
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
        switch badgeStyle {
        case .plain:
            label
        case .soft:
            label.background(tint.opacity(0.15), in: Capsule())
        case .solid:
            label.background(
                badgeContainer ?? tint.opacity(0.2),
                in: RoundedRectangle(cornerRadius: 6)
            )
        }
    }
}

/// Label-left, value-right caption row used inside cards.
struct CardMetricRow: View {
    let label: String
    let value: String
    var valueTint: Color?

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(valueTint ?? .primary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Label above a large monospaced numeral, e.g. "Requests — 1.52K".
struct CardHeadlineMetric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(DashboardTheme.metricFont)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Large monospaced figure with a small mono caption baseline-aligned to
/// the trailing edge — e.g. "29.98 GB" with "of 51.57 GB".
struct CardFigurePair: View {
    let value: String
    var caption: String?
    /// Tint for the figure itself; the caption always stays secondary.
    var tint: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value)
                .font(DashboardTheme.metricFont)
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let caption {
                Spacer(minLength: 8)
                Text(caption)
                    .font(.caption)
                    .monospaced()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Thick full-round usage bar: adaptive track, tinted fill, and optional
/// soft/hard threshold ticks.
struct TrackBar: View {
    let fraction: Double
    let tint: Color
    var softFraction: Double?
    var hardFraction: Double?

    private static let height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let fill = min(1, max(0, fraction)) * width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.primary.opacity(0.08))
                Capsule()
                    .fill(tint)
                    .frame(width: fill)
                if let softFraction {
                    tick(at: min(softFraction, 1) * width)
                }
                if let hardFraction {
                    tick(at: min(hardFraction, 1) * width)
                }
            }
        }
        .frame(height: Self.height)
        .accessibilityElement()
        .accessibilityValue(
            "\(Int((min(1, max(0, fraction)) * 100).rounded())) percent"
        )
    }

    private func tick(at x: CGFloat) -> some View {
        Rectangle()
            .fill(.primary.opacity(0.55))
            .frame(width: 1.5)
            .offset(x: x)
    }
}

// MARK: - Activity

/// Requests and tokens served, with queue counts and an uptime badge.
struct ActivityCard: View {
    let requests: String
    let tokensServed: String
    let promptCompletion: String
    let activeWaiting: String
    var uptimeBadge: String?

    var body: some View {
        MetricCard(title: "Activity", badge: uptimeBadge) {
            VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
                CardHeadlineMetric(label: "Requests", value: requests)
                CardHeadlineMetric(label: "Tokens served", value: tokensServed)
                Spacer(minLength: 0)
                Divider()
                CardMetricRow(label: "Prompt / comp.", value: promptCompletion)
                CardMetricRow(label: "Active / waiting", value: activeWaiting)
            }
        }
    }
}

// MARK: - Throughput

/// Average prefill and generation speeds with uptime and engine state.
struct ThroughputCard: View {
    let averagePrefill: String
    let averageGeneration: String
    let uptime: String
    var engineState: String?

    var body: some View {
        MetricCard(title: "Throughput") {
            VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
                CardHeadlineMetric(label: "Avg prefill", value: averagePrefill)
                CardHeadlineMetric(label: "Avg generation", value: averageGeneration)
                Spacer(minLength: 0)
                Divider()
                CardMetricRow(label: "Uptime", value: uptime)
                if let engineState {
                    CardMetricRow(
                        label: "Engine state",
                        value: engineState,
                        valueTint: .green
                    )
                }
            }
        }
    }
}

// MARK: - Model memory

/// Model-memory usage with the server's soft/hard pressure thresholds
/// marked on the bar.
struct MemoryCard: View {
    let memory: MemoryUsage
    let metrics: MemoryBarMetrics

    var body: some View {
        MetricCard(
            title: "Model Memory",
            badge: badge,
            badgeTint: MemoryPressureTint.numberTint(memory.pressureLevel),
            badgeStyle: .plain
        ) {
            VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
                if let usage {
                    CardFigurePair(
                        value: StatusFormat.bytes(usage.used),
                        caption: "of \(StatusFormat.bytes(usage.total))",
                        tint: MemoryPressureTint.numberTint(
                            memory.pressureLevel
                        )
                    )
                    TrackBar(
                        fraction: usage.fraction,
                        tint: MemoryPressureTint.barTint(memory.pressureLevel),
                        softFraction: metrics.softFraction,
                        hardFraction: metrics.hardFraction
                    )
                    .accessibilityLabel("Model memory used")
                    Spacer(minLength: 0)
                    Divider()
                } else if let pressure = memory.pressureLevel {
                    Text(pressure)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let soft = memory.softBytes {
                    CardMetricRow(label: "Soft limit", value: StatusFormat.bytes(soft))
                }
                if let hard = memory.hardBytes {
                    CardMetricRow(label: "Hard limit", value: StatusFormat.bytes(hard))
                }
            }
        }
    }

    private var usage: (used: Int, total: Int, fraction: Double)? {
        guard let used = memory.usedBytes,
              let total = memory.maxBytes,
              total > 0
        else { return nil }
        return (used, total, min(1, Double(used) / Double(total)))
    }

    private var badge: String? {
        guard let usage else { return memory.pressureLevel }
        return StatusFormat.percent(
            Double(usage.used) / Double(usage.total) * 100
        )
    }
}

// MARK: - KV cache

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
#Preview("Activity + throughput cards") {
    HStack(spacing: DashboardTheme.spaceXS) {
        ActivityCard(
            requests: "1.52K",
            tokensServed: "1.23M",
            promptCompletion: "987.65K / 246.91K",
            activeWaiting: "1 / 0",
            uptimeBadge: "1h 1m"
        )
        ThroughputCard(
            averagePrefill: "812.5 tok/s",
            averageGeneration: "42.1 tok/s",
            uptime: "1h 1m",
            engineState: "Ready"
        )
    }
    .padding()
    .frame(width: 456)
    .preferredColorScheme(.dark)
}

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

#Preview("Memory card — pressure ladder") {
    let makeMemory = { (level: String) in
        MemoryUsage(
            usedBytes: 49_000_000_000,
            maxBytes: 51_570_000_000,
            pressureLevel: level,
            softBytes: 46_400_000_000,
            hardBytes: 48_990_000_000
        )
    }
    return VStack(spacing: DashboardTheme.spaceXS) {
        MemoryCard(
            memory: makeMemory("ok"),
            metrics: MemoryBarMetrics(memory: makeMemory("ok"))
        )
        MemoryCard(
            memory: makeMemory("warn"),
            metrics: MemoryBarMetrics(memory: makeMemory("warn"))
        )
        MemoryCard(
            memory: makeMemory("hard"),
            metrics: MemoryBarMetrics(memory: makeMemory("hard"))
        )
    }
    .padding()
    .frame(width: 456)
    .preferredColorScheme(.light)
}
#endif