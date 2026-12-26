import Foundation
import Testing

@testable import OMLXMenubarStatus

@MainActor
struct SettingsUpdateTests {
    private func makeModel(
        appUpdater: MockAppUpdating
    ) -> SettingsFormModel {
        SettingsFormModel(
            configurationStore: MockConfigurationStore(),
            keyStoreFactory: MockServerAPIKeyStoreFactory(),
            monitorControl: RecordingMonitorReloader(),
            appUpdater: appUpdater
        )
    }

    @Test("Check for Updates forwards to the updater")
    func forwardsToUpdater() {
        let updater = MockAppUpdating()
        let model = makeModel(appUpdater: updater)

        model.checkForUpdates()
        model.checkForUpdates()

        #expect(updater.checkCount == 2)
    }
}