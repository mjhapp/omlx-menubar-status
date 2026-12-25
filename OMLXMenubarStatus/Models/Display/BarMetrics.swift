import Foundation

/// Tick-mark positions for the model-memory bar: where the server's soft and
/// hard pressure thresholds fall within the used/max bar, each 0...1. Nil
/// whenever the underlying bytes cannot produce a position.
struct MemoryBarMetrics: Equatable, Sendable {
    var softFraction: Double?
    var hardFraction: Double?

    init(memory: MemoryUsage?) {
        guard let maxBytes = memory?.maxBytes, maxBytes > 0 else {
            softFraction = nil
            hardFraction = nil
            return
        }
        softFraction = memory?.softBytes
            .flatMap { Self.clampedFraction($0, over: maxBytes) }
        hardFraction = memory?.hardBytes
            .flatMap { Self.clampedFraction($0, over: maxBytes) }
    }

    /// Ratio of `value` to `total`, clamped to 0...1.
    static func clampedFraction(_ value: Int, over total: Int) -> Double {
        min(1, max(0, Double(value) / Double(total)))
    }
}

/// How full the SSD cache is relative to its budget, 0...1. Nil when the
/// server reports no usable budget, no size, or an unavailable cache.
struct CacheBarMetrics: Equatable, Sendable {
    var fillFraction: Double?

    init(cache: SSDCacheUsage?) {
        guard let cache,
              !cache.isUnavailable,
              let budget = cache.diskMaxBytes, budget > 0,
              let usedBytes = cache.totalBytes
        else {
            fillFraction = nil
            return
        }
        fillFraction = MemoryBarMetrics.clampedFraction(usedBytes, over: budget)
    }
}