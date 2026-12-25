import Foundation
import Testing

@testable import OMLXMenubarStatus

struct ServerStatsDTOTests {
    @Test("Decodes the full stats payload")
    func decodesFullPayload() throws {
        let dto = try decodeFixture(ServerStatsDTO.self, Fixtures.statsFull)
        #expect(dto.totalRequests == 1523)
        #expect(dto.totalPromptTokens == 987_654)
        #expect(dto.totalCompletionTokens == 246_913)
        #expect(dto.totalCachedTokens == 512_345)
        #expect(dto.totalTokensServed == 1_234_567)
        #expect(dto.cacheEfficiency == 41.5)
        #expect(dto.avgPrefillTps == 812.5)
        #expect(dto.avgGenerationTps == 42.1)
        #expect(dto.uptimeSeconds == 3661.5)

        let activeModels = try #require(dto.activeModels)
        #expect(activeModels.models?.count == 1)
        #expect(activeModels.models?.first?.id == "Qwen3-8B-4bit")
        #expect(activeModels.models?.first?.generating?.first?.tokensPerSecond == 41.0)
        #expect(activeModels.modelMemoryUsed == 31_501_724_030)
        #expect(activeModels.modelMemoryMax == 88_573_582_832)
        #expect(activeModels.memoryPressure?.pressureLevel == "ok")
        #expect(activeModels.totalActiveRequests == 1)
        #expect(activeModels.totalWaitingRequests == 0)

        let cache = try #require(dto.runtimeCache)
        #expect(cache.totalSizeBytes == 13_314_398_617)
        #expect(cache.totalNumFiles == 312)
        #expect(cache.diskMaxBytes == 53_687_091_200)
        #expect(cache.ssdCacheUnavailable == false)

        let engines = try #require(dto.engines)
        #expect(engines["mlx"]?.version == "0.31.1")
        #expect(engines["mlx"]?.commit == "abc1234")
        #expect(engines["mlx-lm"]?.commit == nil)
    }

    @Test("Missing fields decode as nil")
    func decodesMinimalPayload() throws {
        let dto = try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        #expect(dto.totalRequests == 3)
        #expect(dto.cacheEfficiency == nil)
        #expect(dto.activeModels == nil)
    }

    @Test("Explicit nulls decode as nil")
    func decodesNulls() throws {
        let dto = try decodeFixture(ServerStatsDTO.self, Fixtures.statsWithNulls)
        #expect(dto.totalRequests == nil)
        #expect(dto.cacheEfficiency == nil)
        #expect(dto.activeModels == nil)
    }

    @Test("An echoed API key is never retained")
    func doesNotRetainAPIKey() throws {
        let dto = try decodeFixture(ServerStatsDTO.self, Fixtures.statsWithSecretEcho)
        #expect(dto.totalRequests == 1)
        let retainedKeys = Mirror(reflecting: dto).children.compactMap(\.label)
        let secretLike = retainedKeys.filter { $0.lowercased().contains("key") }
        #expect(secretLike.isEmpty, "DTO must not declare any key-like field, got \(secretLike)")
    }
}
