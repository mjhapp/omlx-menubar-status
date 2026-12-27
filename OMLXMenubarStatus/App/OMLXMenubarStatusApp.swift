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
    // Retained for the app's lifetime: the Sparkle controller keeps its
    // own state (and windows) and must not be deallocated.
    private var appUpdater: SparkleAppUpdating?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = UserDefaultsConfigurationStore()
        // Keychain labels name each server in the access-consent prompt
        // ("OMLX API key — Lab box") instead of an empty name.
        let keyStoreFactory = KeychainServerAPIKeyStoreFactory(
            labelProvider: { serverID in
                guard let server = configuration.servers.first(where: { $0.id == serverID })
                else { return nil }
                return omlxKeychainLabel(forServerNamed: server.displayName)
            }
        )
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
        let appUpdater = SparkleAppUpdating()
        // The stored color-scheme choice pins or unpins every window;
        // the settings picker updates the same control live.
        let appearanceControl = AppKitAppearanceControl()
        appearanceControl.apply(configuration.appAppearance)
        let settingsWindow = SettingsWindowController {
            SettingsFormModel(
                configurationStore: configuration,
                keyStoreFactory: keyStoreFactory,
                monitorControl: coordinator,
                loginItems: SMAppServiceLoginItem(),
                appUpdater: appUpdater,
                appearanceControl: appearanceControl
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
        self.appUpdater = appUpdater
        coordinator.reload()
    }
}