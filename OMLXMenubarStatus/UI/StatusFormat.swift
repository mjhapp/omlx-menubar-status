import Foundation

/// Value formatting shared by the status views. Pure functions so they can
/// be unit-tested and reused by every screen.
enum StatusFormat {
    /// Tokens per second with one decimal, e.g. "42.1".
    static func tokensPerSecond(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    /// Token / request count: grouped below the compact threshold, then
    /// abbreviated with two decimals — "99,999", "123.46K", "1.23M",
    /// "2.50B".
    static func tokens(_ count: Int) -> String {
        guard abs(count) >= Self.compactThreshold else {
            return count.formatted(.number)
        }
        let sign = count < 0 ? "-" : ""
        let magnitude = Double(abs(count))
        let scale: Double
        let suffix: String
        switch magnitude {
        case 1_000_000_000...:
            (scale, suffix) = (1_000_000_000, "B")
        case 1_000_000...:
            (scale, suffix) = (1_000_000, "M")
        default:
            (scale, suffix) = (1_000, "K")
        }
        let scaled = (magnitude / scale)
            .formatted(.number.precision(.fractionLength(2)))
        return sign + scaled + suffix
    }

    /// Counts at or above this switch from grouped digits to K/M/B.
    static let compactThreshold = 100_000

    /// Percentage with one decimal, e.g. "41.5%".
    static func percent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + "%"
    }

    /// Bytes in decimal gigabytes, one decimal, e.g. "29.3GB".
    static func gigabytes(_ bytes: Int) -> String {
        let gigabytes = Double(bytes) / 1_000_000_000
        return gigabytes.formatted(.number.precision(.fractionLength(1))) + "GB"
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