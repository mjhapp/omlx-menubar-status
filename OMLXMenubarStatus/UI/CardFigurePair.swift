import SwiftUI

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