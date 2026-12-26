import Foundation
import Observation

/// Anything that can (re)start the polling loops after a settings change.
@MainActor
protocol MonitorReloader: AnyObject {
    func restart()
}

extension StatusMonitor: MonitorReloader {}

/// Backing state for the settings window: edits, validation, and saving
/// of server configuration. The view stays dumb and binds to this model.
@Observable
@MainActor
final class SettingsFormModel {
    enum Outcome: Equatable {
        case idle
        case saved
        case failed(String)
    }

    var endpointInput: String
    var apiKeyInput: String = ""
    var pollingIntervalInput: TimeInterval
    var menuBarMetricInput: MenuBarMetric
    private(set) var hasStoredAPIKey: Bool
    private(set) var launchAtLoginEnabled: Bool
    private(set) var outcome: Outcome = .idle

    private let configurationStore: any ServerConfigurationStore
    private let apiKeyStore: any APIKeyStore
    private let monitorControl: any MonitorReloader
    private let loginItems: any LoginItemAccess

    init(
        configurationStore: any ServerConfigurationStore,
        apiKeyStore: any APIKeyStore,
        monitorControl: any MonitorReloader,
        loginItems: any LoginItemAccess = SMAppServiceLoginItem()
    ) {
        self.configurationStore = configurationStore
        self.apiKeyStore = apiKeyStore
        self.monitorControl = monitorControl
        self.loginItems = loginItems
        endpointInput = configurationStore.selectedServer?.endpointURL.absoluteString ?? ""
        pollingIntervalInput = configurationStore.pollingInterval
        menuBarMetricInput = configurationStore.menuBarMetric
        hasStoredAPIKey = ((try? apiKeyStore.currentKey())?.isEmpty == false)
        launchAtLoginEnabled = loginItems.isEnabled
    }

    /// Validates and persists the form, then reconnects the monitor.
    func save() {
        let endpoint = endpointInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !endpoint.isEmpty {
            guard let url = validatedURL(endpoint) else {
                outcome = .failed("Enter a full URL like http://192.168.1.20:8000")
                return
            }
            updateSelectedServerURL(url)
        } else {
            removeSelectedServer()
        }
        configurationStore.setPollingInterval(pollingIntervalInput)
        configurationStore.setMenuBarMetric(menuBarMetricInput)

        let apiKey = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !apiKey.isEmpty {
            do {
                try apiKeyStore.save(apiKey)
                hasStoredAPIKey = true
            } catch {
                outcome = .failed("Couldn't store the API key in the Keychain.")
                return
            }
        }
        // An empty key field leaves the stored key untouched.
        apiKeyInput = ""
        monitorControl.restart()
        outcome = .saved
    }

    /// Removes the stored API key and reconnects the monitor.
    func removeAPIKey() {
        do {
            try apiKeyStore.delete()
            hasStoredAPIKey = false
            apiKeyInput = ""
            monitorControl.restart()
            outcome = .saved
        } catch {
            outcome = .failed("Couldn't remove the API key from the Keychain.")
        }
    }

    /// Toggles launch at login immediately; the change takes effect
    /// without needing "Save & Reconnect".
    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try loginItems.setEnabled(enabled)
            launchAtLoginEnabled = enabled
            outcome = .saved
        } catch {
            outcome = .failed("Couldn't change the launch at login setting.")
        }
    }

    /// Point the selected server at `url`, appending a new server when
    /// none is configured. Interim behavior until the Settings server
    /// list editor lands; keeps the single-server flow correct.
    private func updateSelectedServerURL(_ url: URL) {
        var servers = configurationStore.servers
        if let selected = configurationStore.selectedServer,
           let index = servers.firstIndex(where: { $0.id == selected.id })
        {
            servers[index].endpointURL = url
            configurationStore.setServers(servers)
            return
        }
        let server = ServerConfig(endpointURL: url)
        servers.append(server)
        configurationStore.setServers(servers)
        configurationStore.setSelectedServerID(server.id)
    }

    /// Remove the selected server; the next server (if any) takes over.
    private func removeSelectedServer() {
        guard let selected = configurationStore.selectedServer else { return }
        configurationStore.setServers(
            configurationStore.servers.filter { $0.id != selected.id }
        )
        configurationStore.setSelectedServerID(nil)
    }

    private func validatedURL(_ string: String) -> URL? {
        guard let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = url.host,
              !host.isEmpty
        else { return nil }
        return url
    }
}