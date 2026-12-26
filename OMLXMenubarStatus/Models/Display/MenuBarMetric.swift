import Foundation

/// What the menubar shows next to the lightning bolt. The bolt itself is
/// always present with its existing state behavior; the selected metric
/// is an addition, never a replacement.
enum MenuBarMetric: String, CaseIterable, Sendable, Identifiable {
    /// Bolt only — today's behavior and the default.
    case off
    /// Instantaneous generation rate across all generating requests;
    /// reports 0 while nothing generates.
    case liveTokenRate
    /// Used memory as a percent of the server's memory maximum.
    case memoryPercent
    /// SSD prefix cache used as a percent of its budget.
    case cachePercent
    /// Server-reported average generation rate, all-time or session.
    case averageGenerationRate

    var id: String { rawValue }

    /// Human-readable name for the Settings picker.
    var displayName: String {
        switch self {
        case .off: "Off"
        case .liveTokenRate: "Current tokens/sec"
        case .memoryPercent: "Memory used"
        case .cachePercent: "KV cache used"
        case .averageGenerationRate: "Average generation tokens/sec"
        }
    }
}

/// The menubar label text for a metric, derived from the latest snapshot.
/// Nil means "bolt only": the metric is off, or its value is unavailable
/// (offline, not configured, or the server reports nothing usable).
enum MenuBarMetricLabel {
    static func make(metric: MenuBarMetric, snapshot: ServerSnapshot?) -> String? {
        guard let snapshot else { return nil }
        switch metric {
        case .off:
            return nil
        case .liveTokenRate:
            // Explicitly 0 t/s when nothing generates, so the slot never
            // disappears while a server is reachable.
            return rate(snapshot.activity?.liveGenerationRate ?? 0)
        case .memoryPercent:
            return percent(
                value: snapshot.stats?.memory?.usedBytes,
                total: snapshot.stats?.memory?.maxBytes
            )
        case .cachePercent:
            return percent(
                value: snapshot.stats?.ssdCache?.totalBytes,
                total: snapshot.stats?.ssdCache?.diskMaxBytes,
                unavailable: snapshot.stats?.ssdCache?.isUnavailable ?? true
            )
        case .averageGenerationRate:
            guard let average = snapshot.stats?.averageGenerationTokensPerSecond
            else { return nil }
            return rate(average)
        }
    }

    /// "84 t/s" — whole numbers keep the menubar narrow.
    private static func rate(_ tokensPerSecond: Double) -> String {
        String(format: "%.0f t/s", tokensPerSecond)
    }

    /// "62%" from a value/total byte pair.
    private static func percent(
        value: Int?,
        total: Int?,
        unavailable: Bool = false
    ) -> String? {
        guard !unavailable,
              let value,
              let total,
              total > 0
        else { return nil }
        let percent = Int(
            (MemoryBarMetrics.clampedFraction(value, over: total) * 100).rounded()
        )
        return "\(percent)%"
    }
}
