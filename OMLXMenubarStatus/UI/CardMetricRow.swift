import SwiftUI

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