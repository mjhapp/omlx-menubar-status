import Foundation
import Testing

@testable import OMLXMenubarStatus

@MainActor
struct StatusMonitorTests {
    private let statsInterval = 5.0
    private let failureBackoff = 10.0

    private func makeMonitor(
        api: MockOMLXAdminAPI,
        config: MockConfigurationStore,
        clock: FakeClock
    ) -> StatusMonitor {
        StatusMonitor(
            apiKeyStore: MockAPIKeyStore(),
            configurationStore: config,
            makeAPI: { _, _ in api },
            sleep: clock.makeSleep(),
            statsInterval: statsInterval,
            failureBackoff: failureBackoff
        )
    }

    private func configuredStore() throws -> MockConfigurationStore {
        let store = MockConfigurationStore()
        store.endpointURL = try #require(URL(string: "http://192.168.1.20:8000"))
        return store
    }

    @Test("No endpoint means not configured and no polling")
    func notConfigured() async throws {
        let api = MockOMLXAdminAPI()
        let monitor = makeMonitor(api: api, config: MockConfigurationStore(), clock: FakeClock())

        monitor.restart()

        #expect(monitor.connectionPhase == .notConfigured)
        #expect(monitor.snapshot == nil)
        #expect(api.activityCallCount == 0)
        #expect(api.statsCallCount == 0)
    }

    @Test("Polling merges both endpoints and reports online")
    func pollsBothEndpoints() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityBusy)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsFull)
        }
        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: try configuredStore(), clock: clock)

        monitor.restart()
        try await waitFor("snapshot from both endpoints") {
            monitor.connectionPhase == .online
                && monitor.snapshot?.activity != nil
                && monitor.snapshot?.stats != nil
        }
        // Let each loop sleep once so its interval is recorded.
        try await waitFor("first sleep of each loop") { clock.sleeps.count >= 2 }
        monitor.stop()

        let snapshot = try #require(monitor.snapshot)
        #expect(snapshot.activity?.models.count == 2)
        #expect(snapshot.stats?.totalRequests == 1523)
        #expect(monitor.lastFailureMessage == nil)
        #expect(api.activityCallCount >= 1)
        #expect(api.statsCallCount >= 1)
        #expect(clock.sleeps.contains(2)) // configured activity interval
        #expect(clock.sleeps.contains(statsInterval))
    }

    @Test("Unauthorized failures set the phase, message, and backoff")
    func unauthorizedFailureBacksOff() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler { throw OMLXAdminError.unauthorized }
        // The stats loop fails once, then stays quiet for an hour so the
        // activity loop's state is stable and observable.
        api.setStatsHandler { _ in throw OMLXAdminError.server(statusCode: 503) }

        let clock = FakeClock()
        let monitor = StatusMonitor(
            apiKeyStore: MockAPIKeyStore(),
            configurationStore: try configuredStore(),
            makeAPI: { _, _ in api },
            sleep: clock.makeSleep(),
            statsInterval: 3600,
            failureBackoff: failureBackoff
        )

        monitor.restart()
        try await waitFor("unauthorized phase with backoff sleep") {
            monitor.connectionPhase == .unauthorized
                && monitor.lastFailureMessage == "The server rejected the API key."
                && clock.sleeps.contains(failureBackoff)
        }
        monitor.stop()

        #expect(monitor.snapshot == nil)
    }

    @Test("A failing stats poll does not stop activity updates")
    func statsFailureKeepsActivityFlowing() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in throw OMLXAdminError.server(statusCode: 503) }

        let clock = FakeClock()
        let monitor = StatusMonitor(
            apiKeyStore: MockAPIKeyStore(),
            configurationStore: try configuredStore(),
            makeAPI: { _, _ in api },
            sleep: clock.makeSleep(),
            statsInterval: 3600,
            failureBackoff: failureBackoff
        )

        monitor.restart()
        // The stats poll keeps failing (the fake clock makes "backoff"
        // instantaneous), while the activity poll keeps updating.
        try await waitFor("activity polling to continue past stats failures") {
            api.statsCallCount >= 2
                && api.activityCallCount >= 2
                && monitor.snapshot?.stats == nil
                && monitor.snapshot?.activity != nil
        }
        monitor.stop()
    }

    @Test("Recovery from a transport failure returns the monitor to online")
    func recoversAfterTransportFailure() async throws {
        let api = MockOMLXAdminAPI()
        let counter = CallCounter()
        api.setActivityHandler {
            if counter.incrementAndGet() == 1 {
                throw OMLXAdminError.transport("connection refused")
            }
            return try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        }

        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: try configuredStore(), clock: clock)

        monitor.restart()
        try await waitFor("recovery to online after one failure") {
            monitor.connectionPhase == .online
                && monitor.snapshot?.activity != nil
                && clock.sleeps.contains(failureBackoff)
        }
        monitor.stop()

        #expect(monitor.lastFailureMessage == nil)
    }

    @Test("Switching the stats scope restarts polling with the new scope")
    func statsScopeSwitch() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        }
        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: try configuredStore(), clock: clock)

        monitor.restart()
        try await waitFor("the first poll to arrive in session scope") {
            api.recordedStatsScopes.contains(.session)
        }

        monitor.setStatsScope(.alltime)
        try await waitFor("the restart to poll in all-time scope") {
            api.recordedStatsScopes.last == .alltime
        }
        monitor.stop()

        #expect(monitor.statsScope == .alltime)
    }

    @Test("Device info is fetched once per restart and keeps the phase online")
    func deviceInfoFetchedOnce() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        }
        api.setDeviceInfoHandler {
            DeviceInfoDTO(chipName: "M5", chipVariant: "Max", memoryGb: 64, gpuCores: 40)
        }
        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: try configuredStore(), clock: clock)

        monitor.restart()
        try await waitFor("device info to arrive") {
            monitor.deviceInfo?.chipName == "M5"
        }
        // Let the busy polling loops run several more rounds; hardware info
        // is static, so the fetch must not repeat.
        try await waitFor("several activity polls") { api.activityCallCount > 5 }
        #expect(api.deviceInfoCallCount == 1)
        #expect(monitor.connectionPhase == .online)
        monitor.stop()
    }

    @Test("Device info failure never changes the connection phase")
    func deviceInfoFailureIsQuiet() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        }
        api.setDeviceInfoHandler { throw OMLXAdminError.server(statusCode: 500) }
        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: try configuredStore(), clock: clock)

        monitor.restart()
        try await waitFor("activity to arrive") { monitor.snapshot?.activity != nil }
        try await waitFor("several activity polls") { api.activityCallCount > 5 }
        #expect(monitor.connectionPhase == .online)
        #expect(monitor.deviceInfo == nil)
        monitor.stop()
    }

    @Test("Restart replaces the running loops")
    func restartReplacesLoops() async throws {
        let api = MockOMLXAdminAPI()
        api.setActivityHandler {
            try decodeFixture(ServerActivityDTO.self, Fixtures.activityIdle)
        }
        api.setStatsHandler { _ in
            try decodeFixture(ServerStatsDTO.self, Fixtures.statsMinimal)
        }
        let config = try configuredStore()
        let clock = FakeClock()
        let monitor = makeMonitor(api: api, config: config, clock: clock)

        monitor.restart()
        try await waitFor("the first run to poll") { api.activityCallCount >= 1 }
        monitor.restart()
        try await waitFor("the restarted run to poll and apply") {
            api.activityCallCount >= 2
                && monitor.connectionPhase == .online
                && monitor.snapshot?.activity != nil
        }
        monitor.stop()

        #expect(monitor.connectionPhase == .online)
    }
}