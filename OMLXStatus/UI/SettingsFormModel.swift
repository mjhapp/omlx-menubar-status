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
    private(set) var hasStoredAPIKey: Bool
    private(set) var outcome: Outcome = .idle

    private let configurationStore: any ServerConfigurationStore
    private let apiKeyStore: any APIKeyStore
    private let monitorControl: any MonitorReloader

    init(
        configurationStore: any ServerConfigurationStore,
        apiKeyStore: any APIKeyStore,
        monitorControl: any MonitorReloader
    ) {
        self.configurationStore = configurationStore
        self.apiKeyStore = apiKeyStore
        self.monitorControl = monitorControl
        endpointInput = configurationStore.endpointURL?.absoluteString ?? ""
        pollingIntervalInput = configurationStore.pollingInterval
        hasStoredAPIKey = ((try? apiKeyStore.currentKey())?.isEmpty == false)
    }

    /// Validates and persists the form, then reconnects the monitor.
    func save() {
        let endpoint = endpointInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !endpoint.isEmpty {
            guard let url = validatedURL(endpoint) else {
                outcome = .failed("Enter a full URL like http://192.168.1.20:8000")
                return
            }
            configurationStore.setEndpointURL(url)
        } else {
            configurationStore.setEndpointURL(nil)
        }
        configurationStore.setPollingInterval(pollingIntervalInput)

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