import SwiftUI

/// Thick full-round usage bar: adaptive track, tinted fill, and optional
/// soft/hard threshold ticks.
struct TrackBar: View {
    let fraction: Double
    let tint: Color
    var softFraction: Double?
    var hardFraction: Double?

    private static let height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let fill = min(1, max(0, fraction)) * width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.primary.opacity(0.08))
                Capsule()
                    .fill(tint)
                    .frame(width: fill)
                if let softFraction {
                    tick(at: min(softFraction, 1) * width)
                }
                if let hardFraction {
                    tick(at: min(hardFraction, 1) * width)
                }
            }
        }
        .frame(height: Self.height)
        .accessibilityElement()
        .accessibilityValue(
            "\(Int((min(1, max(0, fraction)) * 100).rounded())) percent"
        )
    }

    private func tick(at x: CGFloat) -> some View {
        Rectangle()
            .fill(.primary.opacity(0.55))
            .frame(width: 1.5)
            .offset(x: x)
    }
}