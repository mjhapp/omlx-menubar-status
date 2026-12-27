import Foundation
import Testing

@testable import OMLXMenubarStatus

/// Records restart calls from the settings form.
@MainActor
final class RecordingMonitorReloader: MonitorReloader {
    private(set) var restartCount = 0
    func restart() { restartCount += 1 }
}

private func makeTestEndpoint() throws -> URL {
    try #require(URL(string: "http://192.168.1.20:8000"))
}

@MainActor
struct SettingsFormModelTests {
    private func makeModel(
        config: MockConfigurationStore = MockConfigurationStore(),
        keys: MockServerAPIKeyStoreFactory = MockServerAPIKeyStoreFactory()
    ) -> (SettingsFormModel, MockConfigurationStore, MockServerAPIKeyStoreFactory, RecordingMonitorReloader) {
        let reloader = RecordingMonitorReloader()
        let model = SettingsFormModel(
            configurationStore: config,
            keyStoreFactory: keys,
            monitorControl: reloader,
            appUpdater: MockAppUpdating()
        )
        return (model, config, keys, reloader)
    }

    @Test("The form loads the current servers and their keys")
    func loadsCurrentConfiguration() throws {
        let server = ServerConfig(endpointURL: try makeTestEndpoint(), customName: "Lab")
        let config = MockConfigurationStore()
        config.setServers([server])
        config.setPollingInterval(4)
        let keys = MockServerAPIKeyStoreFactory()
        try keys.keyStore(for: server.id).save("sk-existing")

        let (model, _, _, _) = makeModel(config: config, keys: keys)

        #expect(model.serverDrafts.count == 1)
        #expect(model.serverDrafts[0].endpointInput == "http://192.168.1.20:8000")
        #expect(model.serverDrafts[0].customNameInput == "Lab")
        #expect(model.serverDrafts[0].hasStoredAPIKey)
        #expect(model.selectedServerID == server.id)
        #expect(model.pollingIntervalInput == 4)
    }

    @Test("An empty configuration opens with one blank new row")
    func emptyFleetOpensBlankRow() {
        let (model, _, _, _) = makeModel()

        #expect(model.serverDrafts.count == 1)
        #expect(model.serverDrafts[0].isNew)
        #expect(model.selectedServerID == model.serverDrafts[0].id)
    }

    @Test("selectedServerTag mirrors the optional selection")
    func selectedServerTagRoundTrip() {
        let (model, _, _, _) = makeModel()
        let firstID = model.serverDrafts[0].id

        #expect(model.selectedServerTag == firstID)

        model.selectedServerTag = ""
        #expect(model.selectedServerID == nil)

        model.selectedServerTag = firstID
        #expect(model.selectedServerID == firstID)
    }

    @Test("Saving an invalid URL fails without touching the stores")
    func invalidURLFails() throws {
        let config = MockConfigurationStore()
        let (model, _, _, reloader) = makeModel(config: config)

        model.serverDrafts[0].endpointInput = "not a url"
        model.save()

        guard case .failed = model.outcome else {
            Issue.record("Expected a failure outcome, got \(model.outcome)")
            return
        }
        #expect(config.servers.isEmpty)
        #expect(reloader.restartCount == 0)
    }

    @Test("Saving a valid URL persists it and restarts the monitors")
    func validSave() throws {
        let (model, config, keys, reloader) = makeModel()

        model.serverDrafts[0].endpointInput = "  http://192.168.1.20:8000/admin/  "
        model.serverDrafts[0].apiKeyInput = "sk-new"
        model.pollingIntervalInput = 3
        model.save()

        #expect(model.outcome == .saved)
        let saved = try #require(config.servers.first)
        #expect(saved.endpointURL.absoluteString == "http://192.168.1.20:8000/admin/")
        #expect(config.pollingInterval == 3)
        #expect(config.selectedServerID == saved.id)
        #expect(try keys.keyStore(for: saved.id).currentKey() == "sk-new")
        #expect(model.serverDrafts[0].hasStoredAPIKey)
        #expect(model.serverDrafts[0].apiKeyInput.isEmpty)
        #expect(model.serverDrafts[0].isNew == false)
        #expect(reloader.restartCount == 1)
    }

    @Test("An untouched new row is dropped instead of failing validation")
    func untouchedBlankRowDropped() {
        let (model, config, _, reloader) = makeModel()
        model.addServerDraft()
        #expect(model.serverDrafts.count == 2)

        model.save()

        #expect(model.outcome == .saved)
        #expect(config.servers.isEmpty)
        #expect(reloader.restartCount == 1)
    }

    @Test("An existing server with an empty URL fails validation")
    func existingBlankURLFails() throws {
        let config = MockConfigurationStore()
        config.setServers([ServerConfig(endpointURL: try makeTestEndpoint())])
        let (model, _, _, _) = makeModel(config: config)

        model.serverDrafts[0].endpointInput = ""
        model.save()

        guard case .failed = model.outcome else {
            Issue.record("Expected a failure outcome, got \(model.outcome)")
            return
        }
        #expect(config.servers.count == 1)
    }

    @Test("An empty key field keeps the stored key")
    func emptyKeyLeavesStoredKey() throws {
        let server = ServerConfig(endpointURL: try makeTestEndpoint())
        let config = MockConfigurationStore()
        config.setServers([server])
        let keys = MockServerAPIKeyStoreFactory()
        try keys.keyStore(for: server.id).save("sk-existing")
        let (model, _, _, _) = makeModel(config: config, keys: keys)

        model.serverDrafts[0].apiKeyInput = "   "
        model.save()

        #expect(model.outcome == .saved)
        #expect(try keys.keyStore(for: server.id).currentKey() == "sk-existing")
    }

    @Test("Removing a server deletes its key entry on save")
    func removedServerLosesKeyEntry() throws {
        let kept = ServerConfig(endpointURL: try makeTestEndpoint())
        let removed = ServerConfig(endpointURL: try makeTestEndpoint(), customName: "Old")
        let config = MockConfigurationStore()
        config.setServers([kept, removed])
        let keys = MockServerAPIKeyStoreFactory()
        try keys.keyStore(for: removed.id).save("sk-old")
        let (model, _, _, _) = makeModel(config: config, keys: keys)

        model.removeServerDraft(id: removed.id)
        model.save()

        #expect(model.outcome == .saved)
        #expect(config.servers.map(\.id) == [kept.id])
        #expect(try keys.keyStore(for: removed.id).currentKey() == nil)
    }

    @Test("The followed server persists through the selection picker")
    func selectionPersists() throws {
        let first = ServerConfig(endpointURL: try makeTestEndpoint())
        let second = ServerConfig(
            endpointURL: try makeTestEndpoint(),
            customName: "Second"
        )
        let config = MockConfigurationStore()
        config.setServers([first, second])
        let (model, _, _, _) = makeModel(config: config)

        model.selectedServerID = second.id
        model.save()

        #expect(model.outcome == .saved)
        #expect(config.selectedServerID == second.id)
    }

    @Test("Removing an API key clears it and restarts the monitors")
    func removeAPIKey() throws {
        let server = ServerConfig(endpointURL: try makeTestEndpoint())
        let config = MockConfigurationStore()
        config.setServers([server])
        let keys = MockServerAPIKeyStoreFactory()
        try keys.keyStore(for: server.id).save("sk-existing")
        let (model, _, _, reloader) = makeModel(config: config, keys: keys)

        model.removeAPIKey(serverID: server.id)

        #expect(model.outcome == .saved)
        #expect(model.serverDrafts[0].hasStoredAPIKey == false)
        #expect(try keys.keyStore(for: server.id).currentKey() == nil)
        #expect(reloader.restartCount == 1)
    }

    @Test("The menubar metric loads from the store and persists on save")
    func menuBarMetricRoundTrip() throws {
        let store = MockConfigurationStore()
        store.setMenuBarMetric(.cachePercent)
        let (model, savedStore, _, _) = makeModel(config: store)

        #expect(model.menuBarMetricInput == .cachePercent)

        model.menuBarMetricInput = .liveTokenRate
        model.serverDrafts[0].endpointInput = "http://192.168.1.20:8000"
        model.save()

        #expect(model.outcome == .saved)
        #expect(savedStore.menuBarMetric == .liveTokenRate)
    }

    @Test("The color scheme loads from the store and applies immediately")
    func appAppearanceAppliesImmediately() throws {
        let store = MockConfigurationStore()
        store.setAppAppearance(.dark)
        let control = MockAppearanceControl()
        let model = SettingsFormModel(
            configurationStore: store,
            keyStoreFactory: MockServerAPIKeyStoreFactory(),
            monitorControl: RecordingMonitorReloader(),
            loginItems: MockLoginItemAccess(),
            appUpdater: MockAppUpdating(),
            appearanceControl: control
        )

        #expect(model.appAppearanceInput == .dark)
        #expect(control.applied.isEmpty)

        model.setAppAppearance(.light)

        #expect(model.appAppearanceInput == .light)
        #expect(control.applied == [.light])
        #expect(store.appAppearance == .light)
        #expect(model.outcome == .saved)
    }

    @Test("Row labels prefer the custom name, then the host")
    func rowLabels() {
        let (model, _, _, _) = makeModel()

        model.serverDrafts[0].customNameInput = "  Lab box  "
        #expect(model.serverDrafts[0].displayLabel == "Lab box")

        model.serverDrafts[0].customNameInput = ""
        model.serverDrafts[0].endpointInput = "http://192.168.1.20:8000"
        #expect(model.serverDrafts[0].displayLabel == "192.168.1.20")

        model.serverDrafts[0].endpointInput = ""
        #expect(model.serverDrafts[0].displayLabel == "New server")
    }
}