import SwiftUI

/// How a card's trailing badge reads against its tint.
enum CardBadgeStyle {
    /// Tinted mono text with no container.
    case plain
    /// Soft tinted capsule.
    case soft
    /// Opaque container with rounded-square corners (the hit-rate chip).
    case solid
}