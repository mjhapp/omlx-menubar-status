import Foundation
import Testing

@testable import OMLXMenubarStatus

struct StatusMappingTests {
    @Test("Stats map to the domain model")
    func mapsStats() throws {
        let dto = try decodeFixture(ServerStatsDTO.self, Fixtures.statsFull)
        let stats = ServerStats(dto: dto)
        #expect(stats.totalRequests == 1523)
        #expect(stats.promptTokens == 987_654)
        #expect(stats.cachedTokens == 512_345)
        #expect(stats.tokensServed == 1_234_567)
        #expect(stats.cacheEfficiency == 41.5)
        #expect(stats.averagePrefillTokensPerSecond == 812.5)
        #expect(stats.averageGenerationTokensPerSecond == 42.1)
        #expect(stats.uptimeSeconds == 3661.5)
        #expect(stats.totalActiveRequests == 1)
        #expect(stats.totalWaitingRequests == 0)

        let memory = try #require(stats.memory)
        #expect(memory.usedBytes == 31_501_724_030)
        #expect(memory.maxBytes == 88_573_582_832)
        #expect(memory.pressureLevel == "ok")
        #expect(memory.softBytes == 79_716_224_548)
        #expect(memory.hardBytes == 84_144_903_690)

        let ssdCache = try #require(stats.ssdCache)
        #expect(ssdCache.totalBytes == 13_314_398_617)
        #expect(ssdCache.totalFiles == 312)
        #expect(ssdCache.diskMaxBytes == 53_687_091_200)
        #expect(!ssdCache.isUnavailable)

        #expect(stats.engines.map(\.id) == ["mlx", "mlx-lm"])
        #expect(stats.engines.first?.version == "0.31.1")
    }

    @Test("Minimal stats map without crashing")
    func mapsMinimalStats() {
        let stats = ServerStats(dto: ServerStatsDTO())
        #expect(stats.totalRequests == nil)
        #expect(stats.memory == nil)
        #expect(stats.ssdCache == nil)
        #expect(stats.engines.isEmpty)
    }

    @Test("Busy activity maps models, phases, and rows")
    func mapsBusyActivity() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityBusy)
        let activity = ServerActivity(dto: dto)
        #expect(activity.models.count == 2)
        #expect(activity.totalActiveRequests == 3)
        #expect(activity.totalWaitingRequests == 1)

        let first = try #require(activity.models.first)
        #expect(first.phase == .prefilling)
        #expect(first.prefill?.processedTokens == 640)
        #expect(first.prefill?.totalTokens == 1024)
        #expect(first.prefill?.tokensPerSecond == 900.0)
        #expect(first.prefill?.etaSeconds == 0.42)
        #expect(first.generation?.generatedTokens == 512)
        #expect(first.waitingRequests == 1)
        #expect(first.longestWaitSeconds == 2.5)
        #expect(first.longestWaitPosition == 1)

        let second = try #require(activity.models.last)
        #expect(second.phase == .running)
        #expect(second.engineActivities.count == 1)
        #expect(second.isPinned)
    }

    @Test("Idle activity maps to the idle phase")
    func mapsIdleActivity() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        let activity = ServerActivity(dto: dto)
        #expect(activity.models.count == 1)
        #expect(activity.models.first?.phase == .idle)
        #expect(activity.models.first?.idleSeconds == 44455.94)
        #expect(activity.models.first?.ttlRemainingSeconds == 240.5)
        #expect(activity.models.first?.sizeLabel == "4.7GB")
    }

    @Test("Loading activity maps the server's load estimate")
    func mapsLoadingActivity() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityLoading)
        let model = ModelActivity(dto: try #require(dto.activeModels?.models?.first))
        #expect(model.isLoading)
        let loading = try #require(model.loading)
        #expect(loading.elapsedSeconds == 12.5)
        #expect(loading.estimatedTotalSeconds == 40.0)
        #expect(loading.remainingSeconds == 27.5)
        #expect(model.sizeLabel == "4.7GB")
    }

    @Test("Live generation rate sums every generating row across models")
    func liveGenerationRateSumsAllRows() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityBatchRates)
        let activity = ServerActivity(dto: dto)
        // 41.0 + 23.5 on the first model, 12.25 on the second. The displayed
        // per-model row keeps only the leading entry; the sum covers all.
        #expect(activity.liveGenerationRate == 76.75)
    }

    @Test("Idle activity reports no live rate")
    func liveGenerationRateNilWhenIdle() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        #expect(ServerActivity(dto: dto).liveGenerationRate == nil)
    }

    @Test("Batch counts, longest wait, and stalls map through")
    func batchCountAndStallMapping() {
        let stalled = GeneratingRequestDTO(
            requestId: "g1", elapsedSeconds: 12, generatedTokens: 512,
            tokensPerSecond: 41, lastActivityAgeSeconds: 9.0
        )
        let flowing = GeneratingRequestDTO(
            requestId: "g2", elapsedSeconds: 2, generatedTokens: 64,
            tokensPerSecond: 32, lastActivityAgeSeconds: 0.1
        )
        let dto = ActiveModelDTO(
            id: "m",
            waiting: [
                WaitingRequestDTO(requestId: "w1", queuePosition: 2, elapsedSeconds: 34.0),
                WaitingRequestDTO(requestId: "w2", queuePosition: 1, elapsedSeconds: 8.0),
            ],
            prefilling: [PrefillRequestDTO(), PrefillRequestDTO()],
            generating: [stalled, flowing]
        )
        let model = ModelActivity(dto: dto)

        #expect(model.prefillCount == 2)
        #expect(model.generatingCount == 2)
        #expect(model.longestWaitSeconds == 34.0)
        #expect(model.longestWaitPosition == 2)
        // The displayed row is the most recent; it has gone quiet.
        #expect(model.generation?.isStalled == true)
    }

    @Test("A fresh generating row is not stalled")
    func freshRowNotStalled() {
        let dto = ActiveModelDTO(
            id: "m",
            generating: [GeneratingRequestDTO(
                requestId: "g1", lastActivityAgeSeconds: 0.2
            )]
        )
        #expect(ModelActivity(dto: dto).generation?.isStalled == false)
        // Missing age data never claims a stall.
        #expect(ModelActivity(dto: ActiveModelDTO(
            id: "m", generating: [GeneratingRequestDTO()]
        )).generation?.isStalled == false)
    }

    @Test("Size label prefers the actual size, then the estimate")
    func sizeLabelFallback() {
        let both = ModelActivity(dto: ActiveModelDTO(
            id: "m", estimatedSizeFormatted: "9.9TB", actualSizeFormatted: "4.7GB"
        ))
        #expect(both.sizeLabel == "4.7GB")

        let estimatedOnly = ModelActivity(dto: ActiveModelDTO(
            id: "m", estimatedSizeFormatted: "4.7GB"
        ))
        #expect(estimatedOnly.sizeLabel == "4.7GB")

        #expect(ModelActivity(dto: ActiveModelDTO(id: "m")).sizeLabel == nil)
    }

    @Test("Load progress only maps while the model is loading")
    func loadProgressGatedOnLoading() {
        let loading = ModelActivity(dto: ActiveModelDTO(
            id: "m",
            isLoading: true,
            loadingElapsedSeconds: 1,
            loadingEstimatedSeconds: 10,
            loadingRemainingSecondsEstimate: 9
        ))
        #expect(loading.loading?.elapsedSeconds == 1)

        let idle = ModelActivity(dto: ActiveModelDTO(
            id: "m", loadingElapsedSeconds: 1
        ))
        #expect(idle.loading == nil)
    }

    @Test(arguments: [
        (
            ActiveModelDTO(id: "m", waitingRequests: 3, prefilling: [PrefillRequestDTO()], generating: [GeneratingRequestDTO()], activities: [EngineActivityDTO()]),
            ModelPhase.prefilling
        ),
        (
            ActiveModelDTO(id: "m", waitingRequests: 3, generating: [GeneratingRequestDTO()], activities: [EngineActivityDTO()]),
            ModelPhase.generating
        ),
        (
            ActiveModelDTO(id: "m", waitingRequests: 3, activities: [EngineActivityDTO()]),
            ModelPhase.running
        ),
        (ActiveModelDTO(id: "m", waitingRequests: 1), ModelPhase.waiting),
        (ActiveModelDTO(id: "m"), ModelPhase.idle),
        (ActiveModelDTO(id: nil), ModelPhase.idle),
    ])
    func phasePriority(_ input: (ActiveModelDTO, ModelPhase)) {
        let (dto, expected) = input
        #expect(ModelActivity(dto: dto).phase == expected)
    }

    @Test("A waiting row without the counter still maps to waiting")
    func waitingRowWithoutCounter() {
        let dto = ActiveModelDTO(id: "m", waiting: [WaitingRequestDTO(queuePosition: 1)])
        let model = ModelActivity(dto: dto)
        #expect(model.phase == .waiting)
    }

    @Test("Model without an id falls back to a placeholder")
    func missingIDFallsBack() {
        let model = ModelActivity(dto: ActiveModelDTO())
        #expect(model.id == "unknown")
    }
}
