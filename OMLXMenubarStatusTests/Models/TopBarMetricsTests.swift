import Foundation
import Testing

@testable import OMLXMenubarStatus

struct TopBarMetricsTests {
    @Test("A nil snapshot yields no metrics")
    func nilSnapshot() {
        let metrics = TopBarMetrics.make(snapshot: nil)
        #expect(metrics.averageGenerationRate == nil)
        #expect(metrics.memoryUsed == nil)
        #expect(metrics.memoryPercent == nil)
        #expect(metrics.cacheHit == nil)
    }

    @Test("Formats the average rate, memory, percent, and cache hit")
    func formatsAllMetrics() {
        let stats = ServerStats(
            totalRequests: nil,
            promptTokens: nil,
            completionTokens: nil,
            cachedTokens: nil,
            tokensServed: nil,
            cacheEfficiency: 41.5,
            averagePrefillTokensPerSecond: nil,
            averageGenerationTokensPerSecond: 42.06,
            uptimeSeconds: nil,
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: nil,
            ssdCache: nil
        )
        let memory = MemoryUsage(
            usedBytes: 29_300_000_000,
            maxBytes: 64_000_000_000,
            pressureLevel: "ok"
        )
        let activity = ServerActivity(
            models: [],
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: memory
        )
        let snapshot = ServerSnapshot(
            stats: stats,
            activity: activity,
            updatedAt: .now
        )

        let metrics = TopBarMetrics.make(snapshot: snapshot)
        #expect(metrics.averageGenerationRate == "42.1 t/s")
        #expect(metrics.memoryUsed == "29.3GB")
        #expect(metrics.memoryPercent == 46)
        #expect(metrics.cacheHit == "41.5%")
        #expect(metrics.pressureLevel == "ok")
    }

    @Test("The pressure level drives the memory value's tint")
    func pressureLevelPassesThrough() {
        let memory = MemoryUsage(
            usedBytes: 1,
            maxBytes: 2,
            pressureLevel: "hard"
        )
        let activity = ServerActivity(
            models: [],
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: memory
        )
        let metrics = TopBarMetrics.make(
            snapshot: ServerSnapshot(
                stats: nil,
                activity: activity,
                updatedAt: .now
            )
        )
        #expect(metrics.pressureLevel == "hard")
        #expect(MemoryPressureTint.state(metrics.pressureLevel) == .critical)
    }

    @Test("Memory falls back to the stats memory when activity has none")
    func memoryFallsBackToStats() {
        let stats = ServerStats(
            totalRequests: nil,
            promptTokens: nil,
            completionTokens: nil,
            cachedTokens: nil,
            tokensServed: nil,
            cacheEfficiency: nil,
            averagePrefillTokensPerSecond: nil,
            averageGenerationTokensPerSecond: nil,
            uptimeSeconds: nil,
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: MemoryUsage(
                usedBytes: 1_000_000_000,
                maxBytes: 2_000_000_000,
                pressureLevel: nil
            ),
            ssdCache: nil
        )
        let activity = ServerActivity(
            models: [],
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: nil
        )
        let metrics = TopBarMetrics.make(
            snapshot: ServerSnapshot(
                stats: stats,
                activity: activity,
                updatedAt: .now
            )
        )
        #expect(metrics.memoryUsed == "1.0GB")
        #expect(metrics.memoryPercent == 50)
    }

    @Test("Memory percent is omitted without a usable maximum")
    func memoryPercentNeedsMax() {
        let memory = MemoryUsage(
            usedBytes: 500,
            maxBytes: 0,
            pressureLevel: nil
        )
        let activity = ServerActivity(
            models: [],
            totalActiveRequests: nil,
            totalWaitingRequests: nil,
            memory: memory
        )
        let metrics = TopBarMetrics.make(
            snapshot: ServerSnapshot(
                stats: nil,
                activity: activity,
                updatedAt: .now
            )
        )
        #expect(metrics.memoryUsed == "0.0GB")
        #expect(metrics.memoryPercent == nil)
    }
}