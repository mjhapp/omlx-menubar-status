import SwiftUI
import AppKit

/// Layout tokens for the dashboard redesign, following the Stitch screen's
/// spacing and corner radii. Colors stay semantic except for the two
/// design accents (memory rust, cache green) the screen calls for; both
/// carry dark-mode variants so contrast holds in each appearance.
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

    // MARK: - Card accents

    /// Rust for memory under critical/hard pressure and the design's
    /// primary accent; lightened in dark mode for contrast.
    static let memoryAccent = Color(
        nsColor: Self.adaptive(
            light: NSColor(red: 0.61, green: 0.18, blue: 0.0, alpha: 1),
            dark: NSColor(red: 1.0, green: 0.58, blue: 0.38, alpha: 1)
        )
    )

    /// Deep green for the cache hit-rate chip and budget bar, matching
    /// the design's secondary; lightened in dark mode for contrast.
    static let cacheGreen = Color(
        nsColor: Self.adaptive(
            light: NSColor(red: 0.12, green: 0.42, blue: 0.23, alpha: 1),
            dark: NSColor(red: 0.45, green: 0.85, blue: 0.60, alpha: 1)
        )
    )

    /// Mint container behind the cache chip, matching the design's
    /// secondary-container; a translucent green in dark mode.
    static let cacheContainer = Color(
        nsColor: Self.adaptive(
            light: NSColor(red: 0.77, green: 1.0, blue: 0.80, alpha: 1),
            dark: NSColor(red: 0.45, green: 0.85, blue: 0.60, alpha: 0.22)
        )
    )

    private static func adaptive(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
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