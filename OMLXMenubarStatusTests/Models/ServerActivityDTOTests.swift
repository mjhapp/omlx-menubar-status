import Foundation
import Testing

@testable import OMLXMenubarStatus

struct ServerActivityDTOTests {
    @Test("Decodes busy activity with waiting, prefill, and generate rows")
    func decodesBusyPayload() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityBusy)
        let models = try #require(dto.activeModels?.models)
        #expect(models.count == 2)

        let first = try #require(models.first)
        #expect(first.id == "Qwen3-8B-4bit")
        #expect(first.activeRequests == 2)
        #expect(first.waitingRequests == 1)
        #expect(first.waiting?.first?.queuePosition == 1)
        #expect(first.prefilling?.first?.processed == 640)
        #expect(first.prefilling?.first?.total == 1024)
        #expect(first.prefilling?.first?.speed == 900.0)
        #expect(first.prefilling?.first?.detail == "via M5max")
        #expect(first.generating?.first?.generatedTokens == 512)
        #expect(first.generating?.first?.tokensPerSecond == 41.0)

        let second = try #require(models.last)
        #expect(second.id == "Embedder")
        #expect(second.pinned == true)
        #expect(second.activities?.first?.kind == "embed")

        #expect(dto.activeModels?.totalActiveRequests == 3)
        #expect(dto.activeModels?.totalWaitingRequests == 1)
    }

    @Test("Decodes idle activity")
    func decodesIdlePayload() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        let model = try #require(dto.activeModels?.models?.first)
        #expect(model.idleSeconds == 44455.94)
        #expect(model.prefilling?.isEmpty == true)
        #expect(model.generating?.isEmpty == true)
        #expect(model.waiting?.isEmpty == true)
        #expect(model.estimatedSizeFormatted == "4.7GB")
        #expect(model.ttlRemainingSeconds == 240.5)
    }

    @Test("Decodes a loading model with sizes and a load estimate")
    func decodesLoadingPayload() throws {
        let dto = try decodeFixture(ServerActivityDTO.self, Fixtures.activityLoading)
        let model = try #require(dto.activeModels?.models?.first)
        #expect(model.isLoading == true)
        #expect(model.loadingElapsedSeconds == 12.5)
        #expect(model.loadingEstimatedSeconds == 40.0)
        #expect(model.loadingRemainingSecondsEstimate == 27.5)
        #expect(model.estimatedSize == 4_650_000_000)
        #expect(model.actualSize == 4_650_000_000)
        #expect(model.actualSizeFormatted == "4.7GB")
        #expect(model.estimatedSizeFormatted == "4.7GB")
    }

    @Test("Decodes empty and bare payloads")
    func decodesEmptyPayloads() throws {
        let empty = try decodeFixture(ServerActivityDTO.self, Fixtures.activityEmpty)
        #expect(empty.activeModels?.models?.isEmpty == true)

        let bare = try decodeFixture(ServerActivityDTO.self, Fixtures.activityBare)
        #expect(bare.activeModels == nil)
    }
}
