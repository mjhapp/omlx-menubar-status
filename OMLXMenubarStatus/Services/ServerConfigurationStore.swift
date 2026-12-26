import Foundation

/// User-editable server settings: endpoint URL, polling interval, and
/// menubar metric.
protocol ServerConfigurationStore: Sendable {
    var endpointURL: URL? { get }
    var pollingInterval: TimeInterval { get }
    var menuBarMetric: MenuBarMetric { get }
    func setEndpointURL(_ url: URL?)
    func setPollingInterval(_ interval: TimeInterval)
    func setMenuBarMetric(_ metric: MenuBarMetric)
}

/// UserDefaults-backed implementation. Only non-sensitive settings live
/// here; the API key is kept in the Keychain (see `APIKeyStore`).
struct UserDefaultsConfigurationStore: ServerConfigurationStore {
    static let defaultPollingInterval: TimeInterval = 2
    static let minimumPollingInterval: TimeInterval = 0.5

    enum Keys {
        static let endpointURL = "server.endpointURL"
        static let pollingInterval = "server.pollingInterval"
        static let menuBarMetric = "menubar.metric"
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

    var endpointURL: URL? {
        guard let saved = defaults.string(forKey: Keys.endpointURL), !saved.isEmpty else {
            return nil
        }
        return URL(string: saved)
    }

    var pollingInterval: TimeInterval {
        let saved = defaults.double(forKey: Keys.pollingInterval)
        guard saved >= Self.minimumPollingInterval else {
            return Self.defaultPollingInterval
        }
        return saved
    }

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

    func setEndpointURL(_ url: URL?) {
        if let url {
            defaults.set(url.absoluteString, forKey: Keys.endpointURL)
        } else {
            defaults.removeObject(forKey: Keys.endpointURL)
        }
    }

    func setPollingInterval(_ interval: TimeInterval) {
        defaults.set(
            max(Self.minimumPollingInterval, interval),
            forKey: Keys.pollingInterval
        )
    }
}
