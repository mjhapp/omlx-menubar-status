import SwiftUI

/// Layout tokens for the dashboard redesign, following the Stitch screen's
/// spacing and corner radii. Colors stay semantic — the app keeps the
/// system palette so light/dark appearance and AA contrast come for free.
enum DashboardTheme {
    // MARK: - Spacing scale

    static let spaceXXS: CGFloat = 4
    static let spaceXS: CGFloat = 8
    static let spaceS: CGFloat = 12

    // MARK: - Radii

    static let cornerSmall: CGFloat = 8
    static let cornerLarge: CGFloat = 12

    // MARK: - Cards

    static let cardPadding: CGFloat = 10

    /// Uppercase, tightened card-title style shared by every card.
    static var cardTitleFont: Font {
        .caption.weight(.semibold)
    }

    /// Large monospaced-digit numeral for headline metrics.
    static var metricFont: Font {
        .title3.weight(.semibold).monospacedDigit()
    }

    /// Rounded tinted container behind an icon, like the header bolt.
    static func iconBadge(
        _ systemImage: String,
        tint: Color
    ) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: cornerSmall))
            .accessibilityHidden(true)
    }
}

/// Dashboard card surface: a fill that clearly stands out from the
/// popover's grey vibrancy in both appearances — pure white in light mode,
/// an elevated grey in dark mode — with a soft shadow for separation.
private struct CardSurface: ViewModifier {
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(scheme == .dark ? Color(white: 0.18) : .white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(.quaternary, lineWidth: 1)
            )
            .shadow(
                color: .black.opacity(scheme == .dark ? 0.4 : 0.12),
                radius: 2,
                x: 0,
                y: 1
            )
    }
}

extension View {
    /// Applies the shared dashboard card surface.
    func cardSurface(cornerRadius: CGFloat = DashboardTheme.cornerLarge) -> some View {
        modifier(CardSurface(cornerRadius: cornerRadius))
    }
}