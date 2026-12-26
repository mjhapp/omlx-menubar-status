import Foundation

/// The one-line metric readout for the top-placement bar. Pure display
/// model: every field is preformatted so the view only assembles.
struct TopBarMetrics: Equatable, Sendable {
    /// "42.1 t/s" — average generation rate; nil when unreported.
    var averageGenerationRate: String?
    /// "29.3GB" of used memory; nil when unreported.
    var memoryUsed: String?
    /// Used memory as a whole percent (0...100); nil when unreported.
    var memoryPercent: Int?
    /// "41.5%" cache hit rate; nil when unreported.
    var cacheHit: String?
    /// The server's memory pressure level; drives the value's tint.
    var pressureLevel: String?

    /// Builds the readout from the selected server's latest snapshot.
    static func make(snapshot: ServerSnapshot?) -> TopBarMetrics {
        let stats = snapshot?.stats
        let memory = snapshot?.activity?.memory ?? stats?.memory
        return TopBarMetrics(
            averageGenerationRate: stats?
                .averageGenerationTokensPerSecond
                .map { "\(StatusFormat.tokensPerSecond($0)) t/s" },
            memoryUsed: memory?
                .usedBytes
                .map { StatusFormat.gigabytes($0) },
            memoryPercent: memoryPercent(memory),
            cacheHit: stats?
                .cacheEfficiency
                .map { StatusFormat.percent($0) },
            pressureLevel: memory?.pressureLevel
        )
    }

    private static func memoryPercent(_ memory: MemoryUsage?) -> Int? {
        guard let used = memory?.usedBytes,
              let total = memory?.maxBytes,
              total > 0
        else { return nil }
        return Int(
            (MemoryBarMetrics.clampedFraction(used, over: total) * 100).rounded()
        )
    }
}