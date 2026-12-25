import SwiftUI

/// Capsule status pill for the dashboard header: a tone dot plus a short
/// label from `StatusPill`, e.g. "Idle" or "Generating · 84.2 tok/s".
struct StatusPillBadge: View {
    let pill: StatusPill

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(pill.label)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, DashboardTheme.spaceXS + 1)
        .padding(.vertical, 3)
        .background(tint.opacity(0.15), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pill.label)
    }

    private var tint: Color {
        switch pill.kind {
        case .idle, .notConfigured: .secondary
        case .generating: .green
        case .waiting, .offline: .orange
        case .unauthorized: .red
        }
    }
}

#if DEBUG
#Preview("Pill — idle") {
    StatusPillBadge(pill: StatusPill(kind: .idle))
        .padding()
        .preferredColorScheme(.dark)
}

#Preview("Pill — generating") {
    StatusPillBadge(pill: StatusPill(kind: .generating(rate: 84.2)))
        .padding()
        .preferredColorScheme(.dark)
}

#Preview("Pill — offline") {
    StatusPillBadge(pill: StatusPill(kind: .offline))
        .padding()
        .preferredColorScheme(.dark)
}
#endif