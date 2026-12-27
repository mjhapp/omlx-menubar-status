import SwiftUI

/// Compact server chip for the top bar: status dot, name, and rate.
/// Reachable servers always show a rate — `0.0` while idle — with the
/// text reserving the width of `999.9` so the pill never resizes as
/// rates climb from idle to busy.
struct ServerPill: View {
    /// Widest rate the reserved width must cover; bursts past it grow
    /// the pill by the digit width rather than reserving more.
    private static let placeholderRate = "999.9"

    let entry: ServerFleetEntry

    private var rateText: String? {
        entry.isReachable
            ? StatusFormat.tokensPerSecond(entry.liveGenerationRate ?? 0)
            : nil
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(entry.isReachable ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(entry.displayName)
                .lineLimit(1)
                .truncationMode(.middle)
            if let rateText {
                // The hidden placeholder reserves the width of the
                // widest expected rate; the live value right-aligns
                // inside it.
                ZStack(alignment: .trailing) {
                    Text(Self.placeholderRate).hidden()
                    Text(rateText)
                }
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .font(.caption.weight(.medium))
        .fontDesign(.monospaced)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.quaternary.opacity(0.5), in: .capsule)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        var parts = [entry.displayName]
        parts.append(entry.isReachable ? "reachable" : "unreachable")
        if let rateText {
            parts.append("\(rateText) tokens per second")
        }
        return parts.joined(separator: ", ")
    }
}