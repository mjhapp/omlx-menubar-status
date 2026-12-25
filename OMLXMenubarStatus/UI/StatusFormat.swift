import Foundation

/// Value formatting shared by the status views. Pure functions so they can
/// be unit-tested and reused by every screen.
enum StatusFormat {
    /// Tokens per second with one decimal, e.g. "42.1".
    static func tokensPerSecond(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    /// Grouped token / request count, e.g. "1,234,567".
    static func tokens(_ count: Int) -> String {
        count.formatted(.number)
    }

    /// Percentage with one decimal, e.g. "41.5%".
    static func percent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + "%"
    }

    /// Human-readable byte count using binary units, e.g. "29.3 GB".
    static func bytes(_ value: Int) -> String {
        ByteCountFormatter.string(
            fromByteCount: Int64(value),
            countStyle: .memory
        )
    }

    /// Compact elapsed time: "45s", "12m", "3h 25m", "2d 4h".
    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        guard total >= 0 else { return "0s" }
        if total < 60 { return "\(total)s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h \(minutes % 60)m" }
        return "\(hours / 24)d \(hours % 24)h"
    }
}