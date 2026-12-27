import Foundation
import Observation

/// One configured server paired with its running monitor.
struct ServerEntry: Identifiable {
    var id: String { config.id }
    var config: ServerConfig
    var monitor: StatusMonitor
}

/// Owns one `StatusMonitor` per configured server and tracks which
/// server the dashboard and menubar follow.
///
/// Monitors are keyed by server config identity: a `reload()` keeps a
/// monitor when its config is unchanged and replaces (or stops) the ones
/// that were edited or removed. The same URL may appear twice — each
/// entry has its own id and Keychain account.
///
/// Selection and stats scope are observable mirrors of user choices:
/// they persist through the configuration store but live on the
/// coordinator so views and the status icon can track them.
@Observable
@MainActor
final class FleetCoordinator {
    /// All servers in display order, each with its monitor.
    private(set) var entries: [ServerEntry] = []
    /// The server the user picked; nil falls back to the first entry.
    private(set) var selectedServerID: String?
    /// The statistics window applied to every server.
    private(set) var statsScope: StatsScope = .session

    private let configurationStore: any ServerConfigurationStore
    private let keyStoreFactory: any ServerAPIKeyStoreFactory
    private let makeMonitor: @MainActor (ServerConfig, any APIKeyStore) -> StatusMonitor
    /// Stands in for the UI while no servers are configured: never
    /// polls, always reports `.notConfigured`.
    private let placeholder: StatusMonitor

    init(
        configurationStore: any ServerConfigurationStore,
        keyStoreFactory: any ServerAPIKeyStoreFactory,
        makeMonitor: (@MainActor (ServerConfig, any APIKeyStore) -> StatusMonitor)? = nil
    ) {
        self.configurationStore = configurationStore
        self.keyStoreFactory = keyStoreFactory
        self.makeMonitor = makeMonitor ?? { config, keys in
            StatusMonitor(
                apiKeyStore: keys,
                endpoint: { config.endpointURL },
                pollingInterval: { configurationStore.pollingInterval }
            )
        }
        selectedServerID = configurationStore.selectedServerID
        // The placeholder never starts polling (its endpoint is nil), so
        // its key store is never consulted.
        placeholder = StatusMonitor(
            apiKeyStore: KeychainAPIKeyStore(),
            endpoint: { nil }
        )
    }

    /// The server the dashboard, menubar icon, and metric follow; falls
    /// back to the first entry when the stored selection is stale.
    var selectedEntry: ServerEntry? {
        if let selectedServerID {
            return entries.first { $0.id == selectedServerID }
        }
        return entries.first
    }

    /// The monitor the UI binds to. Never nil: with no servers it is the
    /// inert placeholder in `.notConfigured` state.
    var selectedMonitor: StatusMonitor {
        selectedEntry?.monitor ?? placeholder
    }

    /// Fleet grid rows: one per configured server, in display order.
    var fleetEntries: [ServerFleetEntry] {
        entries.map { entry in
            let online = entry.monitor.connectionPhase == .online
            return ServerFleetEntry(
                id: entry.id,
                displayName: entry.config.displayName,
                liveGenerationRate: online
                    ? entry.monitor.snapshot?.activity?.liveGenerationRate
                    : nil,
                isReachable: online,
                showsInBars: entry.config.showsInBars
            )
        }
    }

    /// Persists the user's server choice.
    func select(_ serverID: String?) {
        selectedServerID = serverID
        configurationStore.setSelectedServerID(serverID)
    }

    /// Rebuilds the fleet from the current configuration: unchanged
    /// configs keep their running monitor, edited or new configs get a
    /// fresh one, and removed servers are stopped and dropped.
    func reload() {
        let servers = configurationStore.servers
        var kept: [ServerEntry] = []
        for config in servers {
            if let existing = entries.first(where: { $0.id == config.id }) {
                if existing.config == config {
                    kept.append(existing)
                    continue
                }
                existing.monitor.stop()
            }
            kept.append(makeEntry(config))
        }
        // Stop monitors for servers that disappeared from the config.
        for existing in entries where !kept.contains(where: { $0.id == existing.id }) {
            existing.monitor.stop()
        }
        entries = kept
        // A selection that no longer exists falls back to the first
        // server; clear the mirror and the stored value to keep them tidy.
        if let selectedServerID,
           !entries.contains(where: { $0.id == selectedServerID })
        {
            select(nil)
        }
        // Fresh monitors start in session scope; bring them in line
        // before the first poll.
        for entry in entries where entry.monitor.statsScope != statsScope {
            entry.monitor.setStatsScope(statsScope)
        }
        for entry in entries {
            entry.monitor.restart()
        }
    }

    /// Settings changed: rebuild from the store, reusing untouched
    /// monitors. Satisfies `MonitorReloader`.
    func restart() {
        reload()
    }

    /// Adopts pre-built entries without touching the configuration store
    /// or starting any polling. For previews and tests only.
    func adopt(entries: [ServerEntry]) {
        self.entries = entries
    }

    /// Applies the statistics window to every server.
    func setStatsScope(_ scope: StatsScope) {
        guard scope != statsScope else { return }
        statsScope = scope
        for entry in entries where entry.monitor.statsScope != scope {
            entry.monitor.setStatsScope(scope)
        }
    }

    private func makeEntry(_ config: ServerConfig) -> ServerEntry {
        ServerEntry(
            config: config,
            monitor: makeMonitor(config, keyStoreFactory.keyStore(for: config.id))
        )
    }
}

extension FleetCoordinator: MonitorReloader {}