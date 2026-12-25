import Foundation
import Testing

@testable import OMLXMenubarStatus

struct MenuBarStatusTests {
    private func snapshot(
        models: [ModelActivity] = [],
        active: Int? = nil,
        waiting: Int? = nil
    ) -> ServerSnapshot {
        ServerSnapshot(
            stats: nil,
            activity: ServerActivity(
                models: models,
                totalActiveRequests: active,
                totalWaitingRequests: waiting,
                memory: nil
            ),
            updatedAt: .now
        )
    }

    @Test("Not configured, offline, and unauthorized states")
    func failureStates() {
        let notConfigured = MenuBarStatus.make(phase: .notConfigured, snapshot: nil)
        #expect(notConfigured.systemImage == "bolt.slash")
        #expect(notConfigured.tone == .neutral)

        let offline = MenuBarStatus.make(phase: .offline, snapshot: nil)
        #expect(offline.title == "Offline")
        #expect(offline.tone == .warning)

        let unauthorized = MenuBarStatus.make(phase: .unauthorized, snapshot: nil)
        #expect(unauthorized.title == "Auth failed")
        #expect(unauthorized.tone == .critical)
    }

    @Test("Online without a snapshot shows a plain bolt")
    func onlineWithoutSnapshot() {
        let status = MenuBarStatus.make(phase: .online, snapshot: nil)
        #expect(status.systemImage == "bolt.fill")
        #expect(status.title == nil)
        #expect(status.tone == .active)
    }

    @Test("Idle online models show the icon without a metric")
    func onlineIdle() {
        let idle = ModelActivity(
            id: "m", phase: .idle, isPinned: false, isLoading: false,
            activeRequests: 0, waitingRequests: 0,
            idleSeconds: 60, prefill: nil, generation: nil, engineActivities: []
        )
        let status = MenuBarStatus.make(phase: .online, snapshot: snapshot(models: [idle]))
        #expect(status.systemImage == "bolt.fill")
        #expect(status.title == nil)
    }

    @Test("A generating model surfaces its token rate")
    func onlineGenerating() {
        let model = ModelActivity(
            id: "m", phase: .generating, isPinned: false, isLoading: false,
            activeRequests: 1, waitingRequests: 0,
            idleSeconds: nil, prefill: nil,
            generation: GenerationProgress(
                generatedTokens: 512, tokensPerSecond: 42.1,
                elapsedSeconds: 12, promptTokens: 256, maxTokens: 4096
            ),
            engineActivities: []
        )
        let status = MenuBarStatus.make(phase: .online, snapshot: snapshot(models: [model]))
        #expect(status.title == "GEN 42.1 tok/s")
        #expect(status.tone == .active)
    }

    @Test("Prefill outranks generation in the menubar metric")
    func prefillOutranksGeneration() {
        let generating = ModelActivity(
            id: "g", phase: .generating, isPinned: false, isLoading: false,
            activeRequests: 1, waitingRequests: 0,
            idleSeconds: nil, prefill: nil,
            generation: GenerationProgress(
                generatedTokens: 1, tokensPerSecond: 40,
                elapsedSeconds: 1, promptTokens: nil, maxTokens: nil
            ),
            engineActivities: []
        )
        let prefilling = ModelActivity(
            id: "p", phase: .prefilling, isPinned: false, isLoading: false,
            activeRequests: 1, waitingRequests: 0,
            idleSeconds: nil,
            prefill: PrefillProgress(
                processedTokens: 100, totalTokens: 1000, tokensPerSecond: 812.5,
                etaSeconds: 1, elapsedSeconds: 0.1, detail: nil
            ),
            generation: nil,
            engineActivities: []
        )
        let status = MenuBarStatus.make(
            phase: .online,
            snapshot: snapshot(models: [generating, prefilling])
        )
        #expect(status.title == "PRE 812.5 tok/s")
    }

    @Test("A waiting queue shows its size when nothing is generating")
    func waitingQueue() {
        let model = ModelActivity(
            id: "m", phase: .waiting, isPinned: false, isLoading: false,
            activeRequests: 0, waitingRequests: 2,
            idleSeconds: nil, prefill: nil, generation: nil, engineActivities: []
        )
        let status = MenuBarStatus.make(phase: .online, snapshot: snapshot(models: [model]))
        #expect(status.systemImage == "hourglass")
        #expect(status.title == "Q 2")
        #expect(status.tone == .warning)
    }
}