import Foundation
import Testing

@testable import OMLXMenubarStatus

/// File-scope so the `@Sendable` endpoint closures can capture it.
private let testEndpoint: URL? = URL(string: "http://192.168.1.20:8000")

@MainActor
struct FleetCoordinatorTests {

    private func makeCoordinator(
        store: MockConfigurationStore = MockConfigurationStore(),
        keys: MockServerAPIKeyStoreFactory = MockServerAPIKeyStoreFactory()
    ) -> (FleetCoordinator, MockConfigurationStore, MockServerAPIKeyStoreFactory) {
        let coordinator = FleetCoordinator(
            configurationStore: store,
            keyStoreFactory: keys
        ) { config, serverKeys in
            StatusMonitor(
                apiKeyStore: serverKeys,
                endpoint: { config.endpointURL },
                pollingInterval: { 2 },
                // Failures end each loop immediately: the fake sleep
                // throws, so nothing polls and nothing sleeps.
                makeAPI: { _, _ in
                    throw OMLXAdminError.transport("Coordinator tests do not poll.")
                },
                sleep: { _ in throw CancellationError() }
            )
        }
        return (coordinator, store, keys)
    }

    private func server(_ customName: String? = nil) throws -> ServerConfig {
        ServerConfig(endpointURL: try #require(testEndpoint), customName: customName)
    }

    @Test("With no servers the selection monitor is the inert placeholder")
    func emptyFleet() {
        let (coordinator, _, _) = makeCoordinator()
        coordinator.reload()

        #expect(coordinator.entries.isEmpty)
        #expect(coordinator.selectedEntry == nil)
        #expect(coordinator.selectedMonitor.connectionPhase == .notConfigured)
    }

    @Test("Each configured server gets an entry and its own key store")
    func oneMonitorPerServer() throws {
        let (coordinator, store, keys) = makeCoordinator()
        let first = try server()
        // The same URL twice: distinct identities, distinct keys.
        let duplicate = try server("Lab box")
        store.setServers([first, duplicate])

        coordinator.reload()

        #expect(coordinator.entries.count == 2)
        #expect(coordinator.entries[0].id != coordinator.entries[1].id)
        let firstKeys = try #require(keys.keyStoreIfExists(for: first.id))
        let duplicateKeys = try #require(keys.keyStoreIfExists(for: duplicate.id))
        #expect(firstKeys !== duplicateKeys)
        // The selected server falls back to the first entry.
        #expect(coordinator.selectedEntry?.id == first.id)
    }

    @Test("Selection persists through the store and survives reloads")
    func selectionPersists() throws {
        let (coordinator, store, _) = makeCoordinator()
        let first = try server()
        let second = try server("Second")
        store.setServers([first, second])
        coordinator.reload()

        coordinator.select(second.id)
        #expect(store.selectedServerID == second.id)
        #expect(coordinator.selectedEntry?.id == second.id)

        coordinator.reload()
        #expect(coordinator.selectedEntry?.id == second.id)
    }

    @Test("A stale selection falls back to the first server")
    func staleSelectionFallsBack() throws {
        let (coordinator, store, _) = makeCoordinator()
        let first = try server()
        let removed = try server("Removed")
        store.setServers([first, removed])
        coordinator.reload()
        coordinator.select(removed.id)

        store.setServers([first])
        coordinator.reload()

        #expect(coordinator.selectedEntry?.id == first.id)
        #expect(store.selectedServerID == nil)
    }

    @Test("Reload reuses monitors for unchanged servers")
    func reloadReusesUnchangedMonitors() throws {
        let (coordinator, store, _) = makeCoordinator()
        store.setServers([try server()])
        coordinator.reload()
        let monitor = try #require(coordinator.entries.first?.monitor)

        coordinator.reload()
        #expect(coordinator.entries.first?.monitor === monitor)
    }

    @Test("Reload replaces the monitor of an edited server")
    func reloadReplacesEditedMonitor() throws {
        let (coordinator, store, _) = makeCoordinator()
        store.setServers([try server()])
        coordinator.reload()
        let oldMonitor = try #require(coordinator.entries.first?.monitor)

        store.setServers([try server("Edited")])
        coordinator.reload()

        #expect(coordinator.entries.first?.monitor !== oldMonitor)
        #expect(coordinator.entries.first?.config.customName == "Edited")
    }

    @Test("Reload drops servers removed from the configuration")
    func reloadDropsRemovedServers() throws {
        let (coordinator, store, _) = makeCoordinator()
        let first = try server()
        let second = try server("Second")
        store.setServers([first, second])
        coordinator.reload()
        #expect(coordinator.entries.count == 2)

        store.setServers([first])
        coordinator.reload()

        #expect(coordinator.entries.count == 1)
        #expect(coordinator.entries.first?.id == first.id)
    }

    @Test("Restarting reloads from the store, picking up new servers")
    func restartPicksUpChanges() throws {
        let (coordinator, store, _) = makeCoordinator()
        coordinator.restart()
        #expect(coordinator.entries.isEmpty)

        store.setServers([try server()])
        coordinator.restart()
        #expect(coordinator.entries.count == 1)
    }

    @Test("The statistics scope applies to every server")
    func statsScopeBroadcasts() throws {
        let (coordinator, store, _) = makeCoordinator()
        store.setServers([try server(), try server("Second")])
        coordinator.reload()

        coordinator.setStatsScope(.alltime)

        for entry in coordinator.entries {
            #expect(entry.monitor.statsScope == .alltime)
        }
    }
}