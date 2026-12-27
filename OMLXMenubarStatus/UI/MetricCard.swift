import SwiftUI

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
    /// The built view value, not an escaping closure: @ViewBuilder on a
    /// stored property (renamed @ContentBuilder in the Xcode 27 SDK;
    /// same type, and this spelling compiles on both toolchains).
    @ViewBuilder let content: Content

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
            content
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