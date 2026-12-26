import Foundation
import Testing

@testable import OMLXMenubarStatus

@MainActor
struct SettingsWindowControllerTests {
    @Test("show opens a titled settings window")
    func showOpensWindow() throws {
        let controller = SettingsWindowController {
            SettingsFormModel(
                configurationStore: MockConfigurationStore(),
                keyStoreFactory: MockServerAPIKeyStoreFactory(),
                monitorControl: RecordingMonitorReloader(),
                appUpdater: MockAppUpdating()
        )
        }

        controller.show()

        let window = try #require(controller.window)
        #expect(window.title == "Settings")
        #expect(window.isVisible)
    }

    @Test("Repeated show calls reuse the same window and model")
    func showReusesWindow() {
        var modelCount = 0
        let controller = SettingsWindowController {
            modelCount += 1
            return SettingsFormModel(
                configurationStore: MockConfigurationStore(),
                keyStoreFactory: MockServerAPIKeyStoreFactory(),
                monitorControl: RecordingMonitorReloader(),
                appUpdater: MockAppUpdating()
        )
        }

        controller.show()
        let first = controller.window
        controller.show()

        #expect(modelCount == 1)
        #expect(controller.window === first)
    }
}