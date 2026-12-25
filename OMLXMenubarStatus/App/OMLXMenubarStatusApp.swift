import SwiftUI

@main
struct OMLXMenubarStatusApp: App {
    private let configurationStore: any ServerConfigurationStore
    private let apiKeyStore: any APIKeyStore
    @State private var monitor: StatusMonitor

    init() {
        let configuration = UserDefaultsConfigurationStore()
        let keys = KeychainAPIKeyStore()
        let monitor = StatusMonitor(
            apiKeyStore: keys,
            configurationStore: configuration
        )
        configurationStore = configuration
        apiKeyStore = keys
        _monitor = State(initialValue: monitor)
        Task { @MainActor in
            monitor.restart()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(monitor: monitor)
        } label: {
            MenuBarLabel(monitor: monitor)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(
                model: SettingsFormModel(
                    configurationStore: configurationStore,
                    apiKeyStore: apiKeyStore,
                    monitorControl: monitor
                )
            )
        }
    }
}