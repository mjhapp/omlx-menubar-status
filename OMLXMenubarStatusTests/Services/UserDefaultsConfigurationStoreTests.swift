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

    @Test("The server list round-trips, duplicates allowed, with custom names")
    func serverListRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.servers.isEmpty)

        let url = try #require(URL(string: "http://192.168.1.20:8000"))
        let servers = [
            ServerConfig(endpointURL: url),
            ServerConfig(endpointURL: url, customName: "Lab box"),
        ]
        store.setServers(servers)

        let loaded = store.servers
        #expect(loaded.count == 2)
        #expect(loaded[0].id != loaded[1].id)
        #expect(loaded[0].endpointURL == url)
        #expect(loaded[0].customName == nil)
        #expect(loaded[1].displayName == "Lab box")
        #expect(loaded[0].displayName == "192.168.1.20")

        store.setServers([])
        #expect(store.servers.isEmpty)
    }

    @Test("Corrupt server JSON reads as an empty list")
    func corruptServerListReadsEmpty() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set(Data("not json".utf8), forKey: UserDefaultsConfigurationStore.Keys.servers)

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.servers.isEmpty)
    }

    @Test("Selection persists and falls back to the first server")
    func selectionPersists() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        let url = try #require(URL(string: "http://192.168.1.20:8000"))
        let first = ServerConfig(endpointURL: url)
        let second = ServerConfig(endpointURL: url, customName: "Second")
        store.setServers([first, second])

        #expect(store.selectedServer?.id == first.id)

        store.setSelectedServerID(second.id)
        #expect(store.selectedServer?.id == second.id)

        store.setSelectedServerID(nil)
        #expect(store.selectedServer?.id == first.id)
    }

    @Test("Saving a list drops a selection that no longer exists")
    func setServersDropsStaleSelection() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        let url = try #require(URL(string: "http://192.168.1.20:8000"))
        let kept = ServerConfig(endpointURL: url)
        let removed = ServerConfig(endpointURL: url)
        store.setServers([kept, removed])
        store.setSelectedServerID(removed.id)

        store.setServers([kept])
        #expect(store.selectedServerID == nil)
        #expect(store.selectedServer?.id == kept.id)
    }

    @Test("A legacy endpoint migrates into the list exactly once")
    func legacyEndpointMigratesOnce() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let legacy = "http://192.168.1.20:8000"
        defaults.store.set(legacy, forKey: UserDefaultsConfigurationStore.Keys.endpointURL)

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        let migrated = store.servers
        #expect(migrated.count == 1)
        #expect(migrated.first?.endpointURL.absoluteString == legacy)

        // The legacy key is retired, so the migration never runs again —
        // edits to the list survive the next read.
        #expect(defaults.store.string(forKey: UserDefaultsConfigurationStore.Keys.endpointURL) == nil)
        let url = try #require(URL(string: "http://mac-mini-01.local:8000"))
        store.setServers(migrated + [ServerConfig(endpointURL: url)])
        #expect(store.servers.count == 2)
    }

    @Test("An empty or invalid legacy endpoint migrates to nothing")
    func emptyLegacyEndpointMigratesToNothing() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set("", forKey: UserDefaultsConfigurationStore.Keys.endpointURL)

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.servers.isEmpty)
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

    @Test("The color scheme defaults to system and round-trips")
    func appAppearanceRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.appAppearance == .system)

        store.setAppAppearance(.dark)
        #expect(store.appAppearance == .dark)

        store.setAppAppearance(.light)
        #expect(store.appAppearance == .light)
    }

    @Test("A corrupt saved color scheme reads as system")
    func corruptAppearanceFallsBackToSystem() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set(
            "not-an-appearance",
            forKey: UserDefaultsConfigurationStore.Keys.appAppearance
        )

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.appAppearance == .system)
    }

    @Test("The window placement defaults to the menubar and round-trips")
    func windowPlacementRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.windowPlacement == .menuBar)

        store.setWindowPlacement(.floating)
        #expect(store.windowPlacement == .floating)

        store.setWindowPlacement(.top)
        #expect(store.windowPlacement == .top)

        store.setWindowPlacement(.side)
        #expect(store.windowPlacement == .side)

        store.setWindowPlacement(.menuBar)
        #expect(store.windowPlacement == .menuBar)
    }

    @Test("Corrupt placement values fall back to the menubar")
    func corruptPlacementFallsBack() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        defaults.store.set(
            "not-a-placement",
            forKey: UserDefaultsConfigurationStore.Keys.windowPlacement
        )
        #expect(store.windowPlacement == .menuBar)

        defaults.store.set(
            "retired-placement",
            forKey: UserDefaultsConfigurationStore.Keys.windowPlacement
        )
        #expect(store.windowPlacement == .menuBar)
    }

    @Test("Both bar positions round-trip independently and clear")
    func barPositionsRoundTrip() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        let store = UserDefaultsConfigurationStore(defaults: defaults.store)

        #expect(store.topBarPosition == nil)
        #expect(store.sideBarPosition == nil)

        store.setTopBarPosition(BarWindowPosition(x: 320, y: 1_400))
        store.setSideBarPosition(BarWindowPosition(x: 1_600, y: 500))
        #expect(store.topBarPosition == BarWindowPosition(x: 320, y: 1_400))
        #expect(store.sideBarPosition == BarWindowPosition(x: 1_600, y: 500))

        store.setTopBarPosition(nil)
        #expect(store.topBarPosition == nil)
        #expect(store.sideBarPosition == BarWindowPosition(x: 1_600, y: 500))
    }

    @Test("Corrupt bar position JSON reads as nil")
    func corruptBarPositionFallsBack() throws {
        let defaults = try makeDefaults()
        defer { defaults.store.removePersistentDomain(forName: defaults.suiteName) }
        defaults.store.set(
            Data("not-json".utf8),
            forKey: UserDefaultsConfigurationStore.Keys.topBarPosition
        )
        defaults.store.set(
            Data("not-json".utf8),
            forKey: UserDefaultsConfigurationStore.Keys.sideBarPosition
        )

        let store = UserDefaultsConfigurationStore(defaults: defaults.store)
        #expect(store.topBarPosition == nil)
        #expect(store.sideBarPosition == nil)
    }
}