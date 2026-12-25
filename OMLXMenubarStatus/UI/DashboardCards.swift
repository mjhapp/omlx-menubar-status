import SwiftUI

/// Bordered card used across the dashboard: uppercase title, optional
/// trailing pill badge, and a content slot. Content-only — every value is
/// handed in as display text.
struct MetricCard<Content: View>: View {
    let title: String
    var badge: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        badge: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.badge = badge
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(DashboardTheme.cardTitleFont)
                    .foregroundStyle(.secondary)
                if let badge {
                    Text(badge)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(.quaternary.opacity(0.5), in: Capsule())
                }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DashboardTheme.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                .fill(.quaternary.opacity(0.25))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }
}

/// Label-left, value-right caption row used inside cards.
struct CardMetricRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.caption)
                .monospacedDigit()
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
                CardMetricRow(label: "Uptime", value: uptime)
                if let engineState {
                    CardMetricRow(label: "Engine state", value: engineState)
                }
            }
        }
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
    .frame(width: 356)
    .preferredColorScheme(.dark)
}
#endif