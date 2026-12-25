import SwiftUI

@main
struct OMLXMenubarStatusApp: App {
    private let configurationStore: any ServerConfigurationStore
    private let apiKeyStore: any APIKeyStore
    @State private var monitor: StatusMonitor
    @State private var settingsWindow: SettingsWindowController

    init() {
        let configuration = UserDefaultsConfigurationStore()
        let keys = KeychainAPIKeyStore()
        let monitor = StatusMonitor(
            apiKeyStore: keys,
            configurationStore: configuration
        )
        let settingsWindow = SettingsWindowController {
            SettingsFormModel(
                configurationStore: configuration,
                apiKeyStore: keys,
                monitorControl: monitor,
                loginItems: SMAppServiceLoginItem()
            )
        }
        configurationStore = configuration
        apiKeyStore = keys
        _monitor = State(initialValue: monitor)
        _settingsWindow = State(initialValue: settingsWindow)
        Task { @MainActor in
            monitor.restart()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(
                monitor: monitor,
                onOpenSettings: { settingsWindow.show() }
            )
        } label: {
            MenuBarLabel(monitor: monitor)
        }
        .menuBarExtraStyle(.window)
    }
}