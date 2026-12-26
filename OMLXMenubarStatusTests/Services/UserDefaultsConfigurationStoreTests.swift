import Foundation
import Testing

@testable import OMLXMenubarStatus

struct UserDefaultsConfigurationStoreTests {
    private struct Defaults {
        let suiteName: String
        let store: UserDefaults
    }

    private func makeDefaults() throws -> Defaults {
        let suiteName = "OMLXMenubarStatusTests.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: suiteName))
        return Defaults(suiteName: suiteName, store: store)
    }

    @Test("Endpoint URL round-trips and clears")
    func endpointURLRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.endpointURL == nil)

        let url = try #require(URL(string: "http://192.168.1.20:8000"))
        store.setEndpointURL(url)
        #expect(store.endpointURL == url)

        store.setEndpointURL(nil)
        #expect(store.endpointURL == nil)
    }

    @Test("An empty saved URL reads as not configured")
    func emptyURLReadsAsNil() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set("", forKey: UserDefaultsConfigurationStore.Keys.endpointURL)

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.endpointURL == nil)
    }

    @Test("The polling interval defaults when unset or invalid")
    func pollingIntervalFallsBackToDefault() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }

        let unset = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(unset.pollingInterval == UserDefaultsConfigurationStore.defaultPollingInterval)

        defaults.store.set(0.1, forKey: UserDefaultsConfigurationStore.Keys.pollingInterval)
        let invalid = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(invalid.pollingInterval == UserDefaultsConfigurationStore.defaultPollingInterval)
    }

    @Test("Set polling intervals persist and clamp to the minimum")
    func pollingIntervalPersists() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        store.setPollingInterval(3.5)
        #expect(store.pollingInterval == 3.5)

        store.setPollingInterval(0.01)
        #expect(store.pollingInterval == UserDefaultsConfigurationStore.minimumPollingInterval)
    }

    @Test("The menubar metric defaults to off and round-trips")
    func menuBarMetricRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.menuBarMetric == .off)

        store.setMenuBarMetric(.memoryPercent)
        #expect(store.menuBarMetric == .memoryPercent)

        store.setMenuBarMetric(.off)
        #expect(store.menuBarMetric == .off)
    }

    @Test("A corrupt saved metric reads as off")
    func corruptMetricFallsBackToOff() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set(
            "not-a-metric",
            forKey: UserDefaultsConfigurationStore.Keys.menuBarMetric
        )

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.menuBarMetric == .off)
    }
}