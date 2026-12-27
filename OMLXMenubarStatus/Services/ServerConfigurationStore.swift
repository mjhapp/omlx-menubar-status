import Foundation

/// User-editable settings: the server list, selected server, polling
/// interval, and menubar metric.
protocol ServerConfigurationStore: Sendable {
    /// All configured servers, in display order. The same URL may appear
    /// more than once; each entry is distinct.
    var servers: [ServerConfig] { get }
    func setServers(_ servers: [ServerConfig])
    /// The server the dashboard and menubar follow; nil falls back to
    /// the first server, if any.
    var selectedServerID: String? { get }
    func setSelectedServerID(_ id: String?)
    var pollingInterval: TimeInterval { get }
    var menuBarMetric: MenuBarMetric { get }
    /// The app's color scheme: follows the system, or pins dark/light.
    var appAppearance: AppAppearance { get }
    /// Where the dashboard window lives; persists across launches.
    var windowPlacement: WindowPlacement { get }
    /// Saved origin of the top-placement bar; nil until the user drags it.
    var topBarPosition: BarWindowPosition? { get }
    /// Saved origin of the side-placement bar; nil until dragged.
    var sideBarPosition: BarWindowPosition? { get }
    /// Rows the user sized the top-placement bar to (at least 1).
    var topBarRowCount: Int { get }
    /// Rows the user sized the side-placement bar to (at least 1).
    var sideBarRowCount: Int { get }
    func setPollingInterval(_ interval: TimeInterval)
    func setMenuBarMetric(_ metric: MenuBarMetric)
    func setAppAppearance(_ appearance: AppAppearance)
    func setWindowPlacement(_ placement: WindowPlacement)
    func setTopBarPosition(_ position: BarWindowPosition?)
    func setSideBarPosition(_ position: BarWindowPosition?)
    func setTopBarRowCount(_ rows: Int)
    func setSideBarRowCount(_ rows: Int)
}

extension ServerConfigurationStore {
    /// The selected server, falling back to the first configured one.
    /// Nil only when no servers are configured.
    var selectedServer: ServerConfig? {
        if let selectedServerID {
            return servers.first { $0.id == selectedServerID }
        }
        return servers.first
    }
}

/// UserDefaults-backed implementation. Only non-sensitive settings live
/// here; the API key is kept in the Keychain (see `APIKeyStore`).
struct UserDefaultsConfigurationStore: ServerConfigurationStore {
    static let defaultPollingInterval: TimeInterval = 2
    static let minimumPollingInterval: TimeInterval = 0.5

    enum Keys {
        /// Legacy single-server endpoint; consumed once by migration.
        static let endpointURL = "server.endpointURL"
        static let pollingInterval = "server.pollingInterval"
        static let menuBarMetric = "menubar.metric"
        static let appAppearance = "appearance.mode"
        static let servers = "servers.list"
        static let selectedServerID = "servers.selectedID"
        static let windowPlacement = "window.placement"
        static let topBarPosition = "window.topBarPosition"
        static let sideBarPosition = "window.sideBarPosition"
        static let topBarRowCount = "window.topBarRowCount"
        static let sideBarRowCount = "window.sideBarRowCount"
    }

    /// Apple documents `UserDefaults` as thread-safe; the box just makes
    /// that explicit for Sendable checking.
    private final class Box: @unchecked Sendable {
        let defaults: UserDefaults
        init(_ defaults: UserDefaults) { self.defaults = defaults }
    }

    private let box: Box

    init(defaults: UserDefaults = .standard) {
        box = Box(defaults)
    }

    private var defaults: UserDefaults { box.defaults }

    // MARK: - Servers

    /// Reads the persisted list, migrating a legacy single endpoint on
    /// first run. Corrupt JSON reads as an empty list.
    var servers: [ServerConfig] {
        if let data = defaults.data(forKey: Keys.servers) {
            let decoded = try? JSONDecoder().decode([ServerConfig].self, from: data)
            return decoded ?? []
        }
        guard let legacy = defaults.string(forKey: Keys.endpointURL),
              !legacy.isEmpty,
              let url = URL(string: legacy)
        else {
            return []
        }
        // One-time migration: seed the list from the legacy endpoint and
        // retire the legacy key so this never runs again.
        let migrated = [ServerConfig(endpointURL: url)]
        if let data = try? JSONEncoder().encode(migrated) {
            defaults.set(data, forKey: Keys.servers)
        }
        defaults.removeObject(forKey: Keys.endpointURL)
        return migrated
    }

    func setServers(_ servers: [ServerConfig]) {
        if let data = try? JSONEncoder().encode(servers) {
            defaults.set(data, forKey: Keys.servers)
        }
        // Drop a stale selection that no longer exists.
        if let selectedServerID,
           !servers.contains(where: { $0.id == selectedServerID }) {
            defaults.removeObject(forKey: Keys.selectedServerID)
        }
    }

    var selectedServerID: String? {
        defaults.string(forKey: Keys.selectedServerID)
    }

    func setSelectedServerID(_ id: String?) {
        if let id {
            defaults.set(id, forKey: Keys.selectedServerID)
        } else {
            defaults.removeObject(forKey: Keys.selectedServerID)
        }
    }

    // MARK: - Polling

    var pollingInterval: TimeInterval {
        let saved = defaults.double(forKey: Keys.pollingInterval)
        guard saved >= Self.minimumPollingInterval else {
            return Self.defaultPollingInterval
        }
        return saved
    }

    func setPollingInterval(_ interval: TimeInterval) {
        defaults.set(
            max(Self.minimumPollingInterval, interval),
            forKey: Keys.pollingInterval
        )
    }

    // MARK: - Menubar metric

    /// Unknown or corrupt values fall back to `.off`.
    var menuBarMetric: MenuBarMetric {
        guard let saved = defaults.string(forKey: Keys.menuBarMetric),
              let metric = MenuBarMetric(rawValue: saved)
        else {
            return .off
        }
        return metric
    }

    func setMenuBarMetric(_ metric: MenuBarMetric) {
        defaults.set(metric.rawValue, forKey: Keys.menuBarMetric)
    }

    // MARK: - Appearance

    /// Unknown or corrupt values fall back to following the system.
    var appAppearance: AppAppearance {
        guard let saved = defaults.string(forKey: Keys.appAppearance),
              let appearance = AppAppearance(rawValue: saved)
        else {
            return .system
        }
        return appearance
    }

    func setAppAppearance(_ appearance: AppAppearance) {
        defaults.set(appearance.rawValue, forKey: Keys.appAppearance)
    }

    // MARK: - Window placement

    /// Unknown or corrupt values fall back to `.menuBar`.
    var windowPlacement: WindowPlacement {
        guard let saved = defaults.string(forKey: Keys.windowPlacement),
              let placement = WindowPlacement(rawValue: saved),
              placement.isAvailable
        else {
            return .menuBar
        }
        return placement
    }

    func setWindowPlacement(_ placement: WindowPlacement) {
        guard placement.isAvailable else { return }
        defaults.set(placement.rawValue, forKey: Keys.windowPlacement)
    }

    // MARK: - Bar positions

    /// Corrupt JSON reads as nil, which restores the default position.
    var topBarPosition: BarWindowPosition? {
        get { Self.decodeBarPosition(defaults.data(forKey: Keys.topBarPosition)) }
        set { Self.encodeBarPosition(newValue, into: defaults, key: Keys.topBarPosition) }
    }

    var sideBarPosition: BarWindowPosition? {
        get { Self.decodeBarPosition(defaults.data(forKey: Keys.sideBarPosition)) }
        set { Self.encodeBarPosition(newValue, into: defaults, key: Keys.sideBarPosition) }
    }

    func setTopBarPosition(_ position: BarWindowPosition?) {
        Self.encodeBarPosition(position, into: defaults, key: Keys.topBarPosition)
    }

    func setSideBarPosition(_ position: BarWindowPosition?) {
        Self.encodeBarPosition(position, into: defaults, key: Keys.sideBarPosition)
    }

    // MARK: - Bar row counts

    /// Unset or corrupt values read as one row.
    var topBarRowCount: Int {
        max(1, defaults.integer(forKey: Keys.topBarRowCount))
    }

    var sideBarRowCount: Int {
        max(1, defaults.integer(forKey: Keys.sideBarRowCount))
    }

    func setTopBarRowCount(_ rows: Int) {
        defaults.set(max(1, rows), forKey: Keys.topBarRowCount)
    }

    func setSideBarRowCount(_ rows: Int) {
        defaults.set(max(1, rows), forKey: Keys.sideBarRowCount)
    }

    private static func decodeBarPosition(_ data: Data?) -> BarWindowPosition? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(BarWindowPosition.self, from: data)
    }

    private static func encodeBarPosition(
        _ position: BarWindowPosition?,
        into defaults: UserDefaults,
        key: String
    ) {
        if let position, let data = try? JSONEncoder().encode(position) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}
