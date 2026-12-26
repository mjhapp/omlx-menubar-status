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

/// App composition root: builds the stores, the fleet coordinator, and
/// the status item's windows. Replaces the old `MenuBarExtra` scene,
/// whose window SwiftUI closed on focus loss.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: FleetCoordinator?
    private var settingsWindow: SettingsWindowController?
    private var statusController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = UserDefaultsConfigurationStore()
        let keyStoreFactory = KeychainServerAPIKeyStoreFactory()
        // One-time migration: move the legacy single-server key into the
        // selected server's per-server entry before any monitor reads it.
        if let server = configuration.selectedServer {
            try? LegacyAPIKeyMigration.migrate(
                into: server.id,
                legacy: KeychainAPIKeyStore(),
                perServer: keyStoreFactory
            )
        }
        let coordinator = FleetCoordinator(
            configurationStore: configuration,
            keyStoreFactory: keyStoreFactory
        )
        let settingsWindow = SettingsWindowController {
            // The key field edits the selected server's entry; with no
            // servers it falls back to the legacy account so a key can
            // still be stored before the first server is added.
            SettingsFormModel(
                configurationStore: configuration,
                apiKeyStore: keyStoreFactory.keyStore(
                    for: configuration.selectedServer?.id ?? "server"
                ),
                monitorControl: coordinator,
                loginItems: SMAppServiceLoginItem()
            )
        }
        let statusController = StatusItemController(
            coordinator: coordinator,
            configurationStore: configuration,
            onOpenSettings: { settingsWindow.show() }
        )
        self.coordinator = coordinator
        self.settingsWindow = settingsWindow
        self.statusController = statusController
        coordinator.reload()
    }
}