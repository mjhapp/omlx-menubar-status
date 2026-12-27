import SwiftUI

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