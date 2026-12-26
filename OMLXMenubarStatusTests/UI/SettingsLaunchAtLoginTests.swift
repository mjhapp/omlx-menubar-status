import Foundation
import Testing

@testable import OMLXMenubarStatus

@MainActor
struct SettingsLaunchAtLoginTests {
    private struct LoginItemFailure: Error {}

    private func makeModel(
        loginItems: MockLoginItemAccess
    ) -> (SettingsFormModel, RecordingMonitorReloader) {
        let reloader = RecordingMonitorReloader()
        let model = SettingsFormModel(
            configurationStore: MockConfigurationStore(),
            keyStoreFactory: MockServerAPIKeyStoreFactory(),
            monitorControl: reloader,
            loginItems: loginItems,
            appUpdater: MockAppUpdating()
        )
        return (model, reloader)
    }

    @Test("The toggle reflects the current service state")
    func reflectsServiceState() {
        let (onModel, _) = makeModel(loginItems: MockLoginItemAccess(enabled: true))
        let (offModel, _) = makeModel(loginItems: MockLoginItemAccess(enabled: false))
        #expect(onModel.launchAtLoginEnabled)
        #expect(!offModel.launchAtLoginEnabled)
    }

    @Test("Enabling updates the service and the model without a reconnect")
    func enablingSucceeds() {
        let items = MockLoginItemAccess()
        let (model, reloader) = makeModel(loginItems: items)

        model.setLaunchAtLogin(true)

        #expect(items.isEnabled)
        #expect(model.launchAtLoginEnabled)
        #expect(model.outcome == .saved)
        #expect(reloader.restartCount == 0)
    }

    @Test("A failing service leaves the toggle and state unchanged")
    func failingServiceKeepsState() {
        let items = MockLoginItemAccess(failure: LoginItemFailure())
        let (model, _) = makeModel(loginItems: items)

        model.setLaunchAtLogin(true)

        #expect(!items.isEnabled)
        #expect(!model.launchAtLoginEnabled)
        guard case .failed = model.outcome else {
            Issue.record("Expected a failure outcome, got \(model.outcome)")
            return
        }
    }
}