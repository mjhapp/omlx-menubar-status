import Foundation
import Testing

@testable import OMLXMenubarStatus

struct DisplayModelTests {
    // MARK: - ServerIdentity

    @Test(arguments: [
        (URL(string: "http://xcalibur:8000"), "xcalibur"),
        (URL(string: "http://mac-mini-01.local:8000"), "mac-mini-01.local"),
        (URL(string: "http://localhost:8000"), "localhost (local)"),
        (URL(string: "http://127.0.0.1:8000"), "127.0.0.1 (local)"),
        (URL(string: "http://[::1]:8000"), "::1 (local)"),
        (nil, "Server"),
    ])
    func displayNameDerivesFromHost(_ input: (URL?, String)) {
        let (url, expected) = input
        #expect(ServerIdentity(url: url).displayName == expected)
    }

    // MARK: - ServerConfig

    @Test("A server's display name prefers the custom name, then the host")
    func serverConfigDisplayName() throws {
        let url = try #require(URL(string: "http://xcalibur:8000"))
        #expect(ServerConfig(endpointURL: url).displayName == "xcalibur")
        #expect(
            ServerConfig(endpointURL: url, customName: "Lab box").displayName
                == "Lab box"
        )
        // Blank custom names fall back to the host derivation.
        #expect(
            ServerConfig(endpointURL: url, customName: "   ").displayName
                == "xcalibur"
        )
        let local = try #require(URL(string: "http://localhost:8000"))
        #expect(ServerConfig(endpointURL: local).displayName == "localhost (local)")
    }

    // MARK: - StatusPill

    @Test("Offline, unauthorized, and not-configured phases label directly")
    func pillPhaseLabels() {
        #expect(
            StatusPill.make(phase: .offline, snapshot: nil).label == "Offline"
        )
        #expect(
            StatusPill.make(phase: .unauthorized, snapshot: nil).label
                == "Check API key"
        )
        #expect(
            StatusPill.make(phase: .notConfigured, snapshot: nil).label
                == "Not set up"
        )
    }

    @Test("An idle online server reports Idle")
    func pillIdle() throws {
        let activity = try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        let pill = StatusPill.make(
            phase: .online,
            snapshot: ServerSnapshot(
                stats: nil, activity: ServerActivity(dto: activity), updatedAt: .now
            )
        )
        #expect(pill.kind == .idle)
        #expect(pill.label == "Idle")
    }

    @Test("Busy models report Generating with the summed live rate")
    func pillGenerating() throws {
        let activity = try decodeFixture(ServerActivityDTO.self, Fixtures.activityBusy)
        let pill = StatusPill.make(
            phase: .online,
            snapshot: ServerSnapshot(
                stats: nil, activity: ServerActivity(dto: activity), updatedAt: .now
            )
        )
        #expect(pill.kind == .generating(rate: 41.0))
        #expect(pill.label == "Generating · 41.0 tok/s")
    }

    @Test("Queued-only activity reports Waiting")
    func pillWaiting() {
        let model = ModelActivity(
            id: "m", phase: .idle, isPinned: false, isLoading: false,
            activeRequests: 0, waitingRequests: 3, idleSeconds: nil,
            prefill: nil, generation: nil, engineActivities: []
        )
        let activity = ServerActivity(
            models: [model],
            totalActiveRequests: 0,
            totalWaitingRequests: 3,
            memory: nil
        )
        let pill = StatusPill.make(
            phase: .online,
            snapshot: ServerSnapshot(stats: nil, activity: activity, updatedAt: .now)
        )
        #expect(pill.kind == .waiting(count: 3))
        #expect(pill.label == "Waiting · 3")
    }

    // MARK: - ServerFleet

    @Test("The fleet renders one reachable entry while online")
    func fleetOnline() {
        let entries = ServerFleet.entries(
            endpointURL: URL(string: "http://xcalibur:8000"),
            phase: .online,
            liveGenerationRate: 41.0
        )
        #expect(entries.count == 1)
        #expect(entries.first?.displayName == "xcalibur")
        #expect(entries.first?.isReachable == true)
        #expect(entries.first?.liveGenerationRate == 41.0)
    }

    @Test("An unreachable server hides its rate")
    func fleetOffline() {
        let entries = ServerFleet.entries(
            endpointURL: URL(string: "http://xcalibur:8000"),
            phase: .offline,
            liveGenerationRate: 41.0
        )
        #expect(entries.first?.isReachable == false)
        #expect(entries.first?.liveGenerationRate == nil)
    }

    @Test("No endpoint means no fleet entries")
    func fleetEmpty() {
        #expect(
            ServerFleet.entries(endpointURL: nil, phase: .online, liveGenerationRate: nil)
                .isEmpty
        )
    }

    // MARK: - BarMetrics

    @Test("Memory thresholds become clamped tick fractions")
    func memoryTickFractions() throws {
        let memory = MemoryUsage(
            usedBytes: 31_501_724_030,
            maxBytes: 88_573_582_832,
            pressureLevel: "ok",
            softBytes: 79_716_224_548,
            hardBytes: 84_144_903_690
        )
        let metrics = MemoryBarMetrics(memory: memory)
        let soft = try #require(metrics.softFraction)
        let hard = try #require(metrics.hardFraction)
        #expect(soft > 0.89 && soft < 0.91)
        #expect(hard > 0.94 && hard < 0.96)
    }

    @Test("Missing thresholds or a zero max produce no ticks")
    func memoryTickAbsent() {
        let partial = MemoryUsage(usedBytes: 1, maxBytes: 10, softBytes: 5)
        let metrics = MemoryBarMetrics(memory: partial)
        #expect(metrics.softFraction == 0.5)
        #expect(metrics.hardFraction == nil)

        #expect(MemoryBarMetrics(memory: nil).softFraction == nil)
        let zeroMax = MemoryUsage(usedBytes: 1, maxBytes: 0, softBytes: 5, hardBytes: 8)
        #expect(MemoryBarMetrics(memory: zeroMax).softFraction == nil)
    }

    @Test("Thresholds beyond the max clamp to full")
    func memoryTicksClamp() {
        let memory = MemoryUsage(
            usedBytes: 100, maxBytes: 100, softBytes: 200, hardBytes: 50
        )
        let metrics = MemoryBarMetrics(memory: memory)
        #expect(metrics.softFraction == 1)
        #expect(metrics.hardFraction == 0.5)
    }

    @Test("The cache bar fills against its budget")
    func cacheFill() throws {
        let cache = SSDCacheUsage(
            totalBytes: 13_314_398_617, totalFiles: 312,
            diskMaxBytes: 53_687_091_200, isUnavailable: false
        )
        let fill = try #require(CacheBarMetrics(cache: cache).fillFraction)
        #expect(fill > 0.24 && fill < 0.26)
    }

    @Test("Cache fill needs a usable budget, size, and available cache")
    func cacheFillAbsent() {
        let noBudget = SSDCacheUsage(
            totalBytes: 10, totalFiles: 1, diskMaxBytes: 0, isUnavailable: false
        )
        #expect(CacheBarMetrics(cache: noBudget).fillFraction == nil)
        let noSize = SSDCacheUsage(
            totalBytes: nil, totalFiles: nil, diskMaxBytes: 100, isUnavailable: false
        )
        #expect(CacheBarMetrics(cache: noSize).fillFraction == nil)
        let unavailable = SSDCacheUsage(
            totalBytes: 10, totalFiles: 1, diskMaxBytes: 100, isUnavailable: true
        )
        #expect(CacheBarMetrics(cache: unavailable).fillFraction == nil)
        #expect(CacheBarMetrics(cache: nil).fillFraction == nil)
    }

    // MARK: - MenuBarMetricLabel

    private func snapshot(
        stats: ServerStats? = nil,
        activity: ServerActivity? = nil
    ) -> ServerSnapshot {
        ServerSnapshot(stats: stats, activity: activity, updatedAt: .now)
    }

    @Test("Off never labels")
    func metricOff() {
        #expect(
            MenuBarMetricLabel.make(
                metric: .off,
                snapshot: snapshot(activity: ServerActivity(models: [], memory: nil))
            ) == nil
        )
    }

    @Test("Every metric is bolt-only without a snapshot")
    func metricWithoutSnapshot() {
        for metric in MenuBarMetric.allCases {
            #expect(MenuBarMetricLabel.make(metric: metric, snapshot: nil) == nil)
        }
    }

    @Test("Live rate reports 0 t/s while idle, the summed rate when busy")
    func metricLiveRate() {
        let idle = ServerActivity(models: [], totalActiveRequests: 0, memory: nil)
        #expect(
            MenuBarMetricLabel.make(metric: .liveTokenRate, snapshot: snapshot(activity: idle))
                == "0 t/s"
        )

        let busy = ServerActivity(
            models: [], totalActiveRequests: 1, memory: nil, liveGenerationRate: 84.2
        )
        #expect(
            MenuBarMetricLabel.make(
                metric: .liveTokenRate, snapshot: snapshot(activity: busy)
            ) == "84 t/s"
        )
    }

    @Test("Memory percent rounds from used over max")
    func metricMemoryPercent() {
        let stats = ServerStats(
            memory: MemoryUsage(
                usedBytes: 31_501_724_030,
                maxBytes: 88_573_582_832,
                pressureLevel: "ok"
            )
        )
        #expect(
            MenuBarMetricLabel.make(
                metric: .memoryPercent, snapshot: snapshot(stats: stats)
            ) == "36%"
        )
        // Missing bytes stay bolt-only rather than lying with a zero.
        #expect(
            MenuBarMetricLabel.make(
                metric: .memoryPercent, snapshot: snapshot(stats: ServerStats())
            ) == nil
        )
    }

    @Test("Cache percent respects budget and unavailability")
    func metricCachePercent() {
        let cache = SSDCacheUsage(
            totalBytes: 13_314_398_617, totalFiles: 312,
            diskMaxBytes: 53_687_091_200, isUnavailable: false
        )
        let stats = ServerStats(ssdCache: cache)
        #expect(
            MenuBarMetricLabel.make(
                metric: .cachePercent, snapshot: snapshot(stats: stats)
            ) == "25%"
        )

        let unavailable = ServerStats(
            ssdCache: SSDCacheUsage(
                totalBytes: 13_314_398_617, totalFiles: 312,
                diskMaxBytes: 53_687_091_200, isUnavailable: true
            )
        )
        #expect(
            MenuBarMetricLabel.make(
                metric: .cachePercent, snapshot: snapshot(stats: unavailable)
            ) == nil
        )
    }

    @Test("Average generation rate labels only when reported")
    func metricAverageRate() {
        let stats = ServerStats(averageGenerationTokensPerSecond: 71.6)
        #expect(
            MenuBarMetricLabel.make(
                metric: .averageGenerationRate, snapshot: snapshot(stats: stats)
            ) == "72 t/s"
        )
        #expect(
            MenuBarMetricLabel.make(
                metric: .averageGenerationRate, snapshot: snapshot(stats: ServerStats())
            ) == nil
        )
    }
}