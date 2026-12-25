import Foundation
import Testing

@testable import OMLXMenubarStatus

struct MenuBarStatusTests {
    private func snapshot(models: [ModelActivity] = []) -> ServerSnapshot {
        ServerSnapshot(
            stats: nil,
            activity: ServerActivity(
                models: models,
                totalActiveRequests: nil,
                totalWaitingRequests: nil,
                memory: nil
            ),
            updatedAt: .now
        )
    }

    private func model(
        id: String = "m",
        phase: ModelPhase,
        waitingRequests: Int = 0,
        generation: GenerationProgress? = nil,
        prefill: PrefillProgress? = nil
    ) -> ModelActivity {
        ModelActivity(
            id: id, phase: phase, isPinned: false, isLoading: false,
            activeRequests: 0, waitingRequests: waitingRequests,
            idleSeconds: nil, prefill: prefill, generation: generation,
            engineActivities: []
        )
    }

    @Test("Not configured, offline, and unauthorized states keep their icons")
    func failureStates() {
        let notConfigured = MenuBarStatus.make(phase: .notConfigured, snapshot: nil)
        #expect(notConfigured.systemImage == "bolt.slash")
        #expect(notConfigured.tone == .neutral)

        let offline = MenuBarStatus.make(phase: .offline, snapshot: nil)
        #expect(offline.systemImage == "exclamationmark.triangle.fill")
        #expect(offline.tone == .warning)

        let unauthorized = MenuBarStatus.make(phase: .unauthorized, snapshot: nil)
        #expect(unauthorized.systemImage == "key.horizontal.fill")
        #expect(unauthorized.tone == .critical)
    }

    @Test("Online without a snapshot shows a plain bolt in the default color")
    func onlineWithoutSnapshot() {
        let status = MenuBarStatus.make(phase: .online, snapshot: nil)
        #expect(status.systemImage == "bolt.fill")
        #expect(status.tone == .primary)
    }

    @Test("Idle online models keep the icon in the default color")
    func onlineIdle() {
        let status = MenuBarStatus.make(
            phase: .online,
            snapshot: snapshot(models: [model(phase: .idle)])
        )
        #expect(status.systemImage == "bolt.fill")
        #expect(status.tone == .primary)
    }

    @Test("A generating model turns the icon green")
    func onlineGenerating() {
        let status = MenuBarStatus.make(
            phase: .online,
            snapshot: snapshot(models: [
                model(
                    phase: .generating,
                    generation: GenerationProgress(
                        generatedTokens: 512, tokensPerSecond: 42.1,
                        elapsedSeconds: 12, promptTokens: 256, maxTokens: 4096
                    )
                ),
            ])
        )
        #expect(status.systemImage == "bolt.fill")
        #expect(status.tone == .active)
    }

    @Test("Prefilling counts as active work and turns the icon green")
    func prefillIsAlsoActive() {
        let status = MenuBarStatus.make(
            phase: .online,
            snapshot: snapshot(models: [
                model(
                    phase: .prefilling,
                    prefill: PrefillProgress(
                        processedTokens: 100, totalTokens: 1000,
                        tokensPerSecond: 812.5, etaSeconds: 1,
                        elapsedSeconds: 0.1, detail: nil
                    )
                ),
            ])
        )
        #expect(status.tone == .active)
    }

    @Test("A waiting queue shows an hourglass without turning green")
    func waitingQueue() {
        let status = MenuBarStatus.make(
            phase: .online,
            snapshot: snapshot(models: [model(phase: .waiting, waitingRequests: 2)])
        )
        #expect(status.systemImage == "hourglass")
        #expect(status.tone == .primary)
    }
}