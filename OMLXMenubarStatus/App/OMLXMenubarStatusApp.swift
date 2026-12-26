import SwiftUI

@main
struct OMLXMenubarStatusApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    var body: some Scene {
        // The menubar shell lives in `AppDelegate` (`StatusItemController`);
        // this empty Settings scene exists only to satisfy the App
        // protocol. Settings themselves are presented by
        // `SettingsWindowController`, which surfaces reliably in
        // `LSUIElement` apps.
        Settings { EmptyView() }
    }
}

/// App composition root: builds the stores and monitor, then owns the
/// status item and its windows. Replaces the old `MenuBarExtra` scene,
/// whose window SwiftUI closed on focus loss.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: StatusMonitor?
    private var settingsWindow: SettingsWindowController?
    private var statusController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = UserDefaultsConfigurationStore()
        let keys = KeychainAPIKeyStore()
        let monitor = StatusMonitor(
            apiKeyStore: keys,
            endpoint: { configuration.selectedServer?.endpointURL },
            pollingInterval: { configuration.pollingInterval }
        )
        let settingsWindow = SettingsWindowController {
            SettingsFormModel(
                configurationStore: configuration,
                apiKeyStore: keys,
                monitorControl: monitor,
                loginItems: SMAppServiceLoginItem()
            )
        }
        let statusController = StatusItemController(
            monitor: monitor,
            configurationStore: configuration,
            onOpenSettings: { settingsWindow.show() }
        )
        self.monitor = monitor
        self.settingsWindow = settingsWindow
        self.statusController = statusController
        monitor.restart()
    }
}