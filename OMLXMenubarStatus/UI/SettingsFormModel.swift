import Foundation
import Observation

/// Anything that can (re)start the polling loops after a settings change.
@MainActor
protocol MonitorReloader: AnyObject {
    func restart()
}

extension StatusMonitor: MonitorReloader {}

/// One editable server row in the settings form.
///
/// `id` is the persisted server identity — also the Keychain account for
/// the server's API key. Editing the URL never changes the id, so the
/// stored key follows the server.
struct ServerDraft: Identifiable, Equatable {
    var id: String
    var endpointInput: String
    var customNameInput: String
    var apiKeyInput: String = ""
    var hasStoredAPIKey: Bool
    /// True when the row was added in this editing session and has never
    /// been persisted; an untouched new row is dropped on save instead of
    /// failing validation.
    var isNew: Bool

    /// Row label in the "Dashboard follows" picker.
    var displayLabel: String {
        let custom = customNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let endpoint = endpointInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if let host = URL(string: endpoint)?.host, !host.isEmpty { return host }
        return "New server"
    }
}

extension ServerDraft {
    /// Placeholder for a row that no longer exists; the binding never
    /// writes through it.
    static let fallback = ServerDraft(
        id: "",
        endpointInput: "",
        customNameInput: "",
        hasStoredAPIKey: false,
        isNew: false
    )
}

/// Backing state for the settings window: the server list, per-server API
/// keys, and app-wide options. The view stays dumb and binds to this model.
@Observable
@MainActor
final class SettingsFormModel {
    enum Outcome: Equatable {
        case idle
        case saved
        case failed(String)
    }

    var serverDrafts: [ServerDraft]
    /// The server the dashboard and menubar follow; always one of the
    /// draft ids (nil only when no servers exist).
    var selectedServerID: String?
    var pollingIntervalInput: TimeInterval
    var menuBarMetricInput: MenuBarMetric
    private(set) var launchAtLoginEnabled: Bool
    private(set) var outcome: Outcome = .idle

    private let configurationStore: any ServerConfigurationStore
    private let keyStoreFactory: any ServerAPIKeyStoreFactory
    private let monitorControl: any MonitorReloader
    private let loginItems: any LoginItemAccess
    private let appUpdater: any AppUpdating

    init(
        configurationStore: any ServerConfigurationStore,
        keyStoreFactory: any ServerAPIKeyStoreFactory,
        monitorControl: any MonitorReloader,
        loginItems: any LoginItemAccess = SMAppServiceLoginItem(),
        appUpdater: any AppUpdating
    ) {
        self.configurationStore = configurationStore
        self.keyStoreFactory = keyStoreFactory
        self.monitorControl = monitorControl
        self.loginItems = loginItems
        self.appUpdater = appUpdater
        launchAtLoginEnabled = loginItems.isEnabled
        pollingIntervalInput = configurationStore.pollingInterval
        menuBarMetricInput = configurationStore.menuBarMetric
        serverDrafts = configurationStore.servers.map { config in
            let key = try? keyStoreFactory.keyStore(for: config.id).currentKey()
            return ServerDraft(
                id: config.id,
                endpointInput: config.endpointURL.absoluteString,
                customNameInput: config.customName ?? "",
                hasStoredAPIKey: key?.isEmpty == false,
                isNew: false
            )
        }
        // An empty fleet opens with one blank row so adding the first
        // server is a typing task, not a button hunt.
        if serverDrafts.isEmpty {
            serverDrafts = [Self.blankDraft()]
        }
        let storedSelection = configurationStore.selectedServerID
        if serverDrafts.contains(where: { $0.id == storedSelection }) {
            selectedServerID = storedSelection
        } else {
            selectedServerID = serverDrafts.first?.id
        }
    }

    /// Adds a blank row; it becomes the followed server when none is.
    func addServerDraft() {
        let draft = Self.blankDraft()
        serverDrafts.append(draft)
        if selectedServerID == nil {
            selectedServerID = draft.id
        }
    }

    /// Removes a row. Its Keychain key is deleted when the change is
    /// saved, not now, so closing the window keeps everything consistent.
    func removeServerDraft(id: String) {
        serverDrafts.removeAll { $0.id == id }
        if selectedServerID == id {
            selectedServerID = serverDrafts.first?.id
        }
    }

    /// Deletes the API key of one server and reconnects the monitors.
    func removeAPIKey(serverID: String) {
        do {
            try keyStoreFactory.keyStore(for: serverID).delete()
            if let index = serverDrafts.firstIndex(where: { $0.id == serverID }) {
                serverDrafts[index].hasStoredAPIKey = false
                serverDrafts[index].apiKeyInput = ""
            }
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

    /// Runs the updater's check-for-updates flow. Sparkle shows its own
    /// UI for results, downloads, and install — the model just kicks
    /// it off.
    func checkForUpdates() {
        appUpdater.checkForUpdates()
    }

    /// Validates every row, persists the server list and keys, then
    /// reconnects the fleet. Untouched new rows are dropped silently.
    func save() {
        var configs: [ServerConfig] = []
        for (offset, draft) in serverDrafts.enumerated() {
            let endpoint = draft.endpointInput
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if endpoint.isEmpty {
                if draft.isNew { continue }
                outcome = .failed(
                    "Enter a URL for server \(offset + 1), or remove its row."
                )
                return
            }
            guard let url = validatedURL(endpoint) else {
                outcome = .failed(
                    "Enter a full URL like http://192.168.1.20:8000 "
                        + "for server \(offset + 1)."
                )
                return
            }
            let custom = draft.customNameInput
                .trimmingCharacters(in: .whitespacesAndNewlines)
            configs.append(
                ServerConfig(
                    id: draft.id,
                    endpointURL: url,
                    customName: custom.isEmpty ? nil : custom
                )
            )
        }

        // Persist keys first: a Keychain failure must not leave the
        // server list and its keys out of sync.
        for (index, config) in configs.enumerated() {
            let apiKey = serverDrafts.first(where: { $0.id == config.id })?
                .apiKeyInput
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !apiKey.isEmpty {
                do {
                    try keyStoreFactory.keyStore(for: config.id).save(apiKey)
                } catch {
                    outcome = .failed(
                        "Couldn't store the API key for server \(index + 1)."
                    )
                    return
                }
            }
        }

        // Servers removed in this session lose their key entries.
        let storedIDs = Set(configurationStore.servers.map(\.id))
        let keptIDs = Set(configs.map(\.id))
        for removedID in storedIDs.subtracting(keptIDs) {
            try? keyStoreFactory.keyStore(for: removedID).delete()
        }

        configurationStore.setServers(configs)
        if let selection = selectedServerID, keptIDs.contains(selection) {
            configurationStore.setSelectedServerID(selection)
        } else {
            selectedServerID = configs.first?.id
            configurationStore.setSelectedServerID(selectedServerID)
        }
        configurationStore.setPollingInterval(pollingIntervalInput)
        configurationStore.setMenuBarMetric(menuBarMetricInput)

        // Reload the rows from what was actually persisted.
        serverDrafts = configs.map { config in
            ServerDraft(
                id: config.id,
                endpointInput: config.endpointURL.absoluteString,
                customNameInput: config.customName ?? "",
                hasStoredAPIKey: hasKey(serverID: config.id),
                isNew: false
            )
        }
        if serverDrafts.isEmpty {
            serverDrafts = [Self.blankDraft()]
            selectedServerID = nil
        } else if let selection = selectedServerID,
                  !serverDrafts.contains(where: { $0.id == selection })
        {
            selectedServerID = serverDrafts.first?.id
        }
        monitorControl.restart()
        outcome = .saved
    }

    private static func blankDraft() -> ServerDraft {
        ServerDraft(
            id: UUID().uuidString,
            endpointInput: "",
            customNameInput: "",
            hasStoredAPIKey: false,
            isNew: true
        )
    }

    private func hasKey(serverID: String) -> Bool {
        ((try? keyStoreFactory.keyStore(for: serverID).currentKey())?.isEmpty == false)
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