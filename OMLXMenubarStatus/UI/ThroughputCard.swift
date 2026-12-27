import SwiftUI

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
#endif