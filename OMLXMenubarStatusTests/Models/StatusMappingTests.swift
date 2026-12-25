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
    }

    @Test("Minimal stats map without crashing")
    func mapsMinimalStats() {
        let stats = ServerStats(dto: ServerStatsDTO())
        #expect(stats.totalRequests == nil)
        #expect(stats.memory == nil)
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
