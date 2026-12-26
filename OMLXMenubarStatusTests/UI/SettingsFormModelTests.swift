import Foundation
import Testing

@testable import OMLXMenubarStatus

/// Records restart calls from the settings form.
@MainActor
final class RecordingMonitorReloader: MonitorReloader {
    private(set) var restartCount = 0
    func restart() { restartCount += 1 }
}

@MainActor
struct SettingsFormModelTests {
    private func makeModel(
        config: MockConfigurationStore = MockConfigurationStore(),
        keys: MockAPIKeyStore = MockAPIKeyStore()
    ) -> (SettingsFormModel, MockConfigurationStore, MockAPIKeyStore, RecordingMonitorReloader) {
        let reloader = RecordingMonitorReloader()
        let model = SettingsFormModel(
            configurationStore: config,
            apiKeyStore: keys,
            monitorControl: reloader
        )
        return (model, config, keys, reloader)
    }

    @Test("The form loads the current configuration")
    func loadsCurrentConfiguration() throws {
        let config = MockConfigurationStore()
        config.endpointURL = try #require(URL(string: "http://192.168.1.20:8000"))
        config.setPollingInterval(4)
        let keys = MockAPIKeyStore()
        try keys.save("sk-existing")

        let (model, _, _, _) = makeModel(config: config, keys: keys)

        #expect(model.endpointInput == "http://192.168.1.20:8000")
        #expect(model.pollingIntervalInput == 4)
        #expect(model.hasStoredAPIKey)
    }

    @Test("Saving an invalid URL fails without touching the stores")
    func invalidURLFails() throws {
        let config = MockConfigurationStore()
        let (model, _, _, reloader) = makeModel(config: config)

        model.endpointInput = "not a url"
        model.save()

        guard case .failed = model.outcome else {
            Issue.record("Expected a failure outcome, got \(model.outcome)")
            return
        }
        #expect(config.endpointURL == nil)
        #expect(reloader.restartCount == 0)
    }

    @Test("Saving a valid URL persists it and restarts the monitor")
    func validSave() throws {
        let (model, config, _, reloader) = makeModel()

        model.endpointInput = "  http://192.168.1.20:8000/admin/  "
        model.apiKeyInput = "sk-new"
        model.pollingIntervalInput = 3
        model.save()

        #expect(model.outcome == .saved)
        let url = try #require(config.endpointURL)
        #expect(url.absoluteString == "http://192.168.1.20:8000/admin/")
        #expect(config.pollingInterval == 3)
        #expect(model.hasStoredAPIKey)
        #expect(model.apiKeyInput == "")
        #expect(reloader.restartCount == 1)
    }

    @Test("An empty key field keeps the stored key")
    func emptyKeyLeavesStoredKey() throws {
        let keys = MockAPIKeyStore()
        try keys.save("sk-existing")
        let (model, _, _, _) = makeModel(keys: keys)

        model.endpointInput = "http://192.168.1.20:8000"
        model.apiKeyInput = "   "
        model.save()

        #expect(model.outcome == .saved)
        #expect(try keys.currentKey() == "sk-existing")
        #expect(model.hasStoredAPIKey)
    }

    @Test("Saving with an empty URL clears the endpoint")
    func emptyURLClearsEndpoint() throws {
        let config = MockConfigurationStore()
        config.endpointURL = URL(string: "http://192.168.1.20:8000")
        let (model, _, _, reloader) = makeModel(config: config)

        model.endpointInput = ""
        model.save()

        #expect(model.outcome == .saved)
        #expect(config.endpointURL == nil)
        #expect(reloader.restartCount == 1)
    }

    @Test("Removing the API key clears it and restarts the monitor")
    func removeAPIKey() throws {
        let keys = MockAPIKeyStore()
        try keys.save("sk-existing")
        let (model, _, _, reloader) = makeModel(keys: keys)

        model.removeAPIKey()

        #expect(model.outcome == .saved)
        #expect(model.hasStoredAPIKey == false)
        #expect(try keys.currentKey() == nil)
        #expect(reloader.restartCount == 1)
    }

    @Test("The menubar metric loads from the store and persists on save")
    func menuBarMetricRoundTrip() throws {
        let store = MockConfigurationStore()
        store.setMenuBarMetric(.cachePercent)
        let (model, savedStore, _, _) = makeModel(config: store)

        #expect(model.menuBarMetricInput == .cachePercent)

        model.menuBarMetricInput = .liveTokenRate
        model.endpointInput = "http://192.168.1.20:8000"
        model.save()

        #expect(model.outcome == .saved)
        #expect(savedStore.menuBarMetric == .liveTokenRate)
    }
}