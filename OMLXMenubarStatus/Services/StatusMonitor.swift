import Foundation
import Observation
import os

/// Drives the polling loops and publishes the current server state.
///
/// - The activity endpoint is polled every configured interval (default 2 s).
/// - The stats endpoint is polled every 5 s.
/// - Any failure backs off for 10 s and moves `connectionPhase` to
///   `.unauthorized` or `.offline`.
///
/// All polling runs in child tasks of the main actor, so published state
/// only changes on the main actor and views can read it directly.
@Observable
@MainActor
final class StatusMonitor {
    static let defaultStatsInterval: TimeInterval = 5
    static let defaultFailureBackoff: TimeInterval = 10

    /// Latest merged view of both endpoints, if anything has arrived yet.
    private(set) var snapshot: ServerSnapshot?
    /// Reachability / auth state driving the menubar icon and color.
    private(set) var connectionPhase: ConnectionPhase = .notConfigured
    /// Sensitive-information-free failure text, cleared on success.
    private(set) var lastFailureMessage: String?
    /// Statistics window used for the stats endpoint.
    private(set) var statsScope: StatsScope = .session
    /// Static server hardware description, fetched once per restart.
    private(set) var deviceInfo: DeviceInfo?
    /// Endpoint currently polled, feeding the server picker and fleet.
    private(set) var endpointURL: URL?

    private let apiKeyStore: any APIKeyStore
    private let endpoint: @Sendable () -> URL?
    private let pollingInterval: @Sendable () -> TimeInterval
    private let makeAPI: @Sendable (URL, String?) throws -> any OMLXAdminAPI
    private let sleep: @Sendable (TimeInterval) async throws -> Void
    private let statsInterval: TimeInterval
    private let failureBackoff: TimeInterval

    private var activityTask: Task<Void, Never>?
    private var statsTask: Task<Void, Never>?
    private var deviceInfoTask: Task<Void, Never>?

    /// One monitor polls exactly one server. The endpoint and interval are
    /// closures so a fleet of monitors can share the global polling
    /// interval while each keeps its own endpoint and key store.
    init(
        apiKeyStore: any APIKeyStore,
        endpoint: @escaping @Sendable () -> URL?,
        pollingInterval: @escaping @Sendable () -> TimeInterval = {
            UserDefaultsConfigurationStore.defaultPollingInterval
        },
        makeAPI: @escaping @Sendable (URL, String?) throws -> any OMLXAdminAPI = { url, apiKey in
            OMLXHTTPClient(baseURL: url, apiKey: apiKey)
        },
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { interval in
            try await Task.sleep(nanoseconds: UInt64(max(0, interval) * 1_000_000_000))
        },
        statsInterval: TimeInterval = StatusMonitor.defaultStatsInterval,
        failureBackoff: TimeInterval = StatusMonitor.defaultFailureBackoff,
        initialState: (snapshot: ServerSnapshot, phase: ConnectionPhase)? = nil,
        initialDeviceInfo: DeviceInfo? = nil
    ) {
        self.apiKeyStore = apiKeyStore
        self.endpoint = endpoint
        self.pollingInterval = pollingInterval
        self.makeAPI = makeAPI
        self.sleep = sleep
        self.statsInterval = statsInterval
        self.failureBackoff = failureBackoff
        // Seeds published state for previews and tests; a running app
        // leaves this nil and lets polling populate it.
        snapshot = initialState?.snapshot
        connectionPhase = initialState?.phase ?? .notConfigured
        deviceInfo = initialDeviceInfo
        endpointURL = endpoint()
    }

    /// Re-reads the endpoint and restarts both polling loops. Call after
    /// any settings change (URL, polling interval, or API key).
    func restart() {
        stop()
        guard let serverEndpoint = endpoint() else {
            endpointURL = nil
            connectionPhase = .notConfigured
            return
        }
        endpointURL = serverEndpoint

        let api: any OMLXAdminAPI
        do {
            api = try makeAPI(serverEndpoint, try apiKeyStore.currentKey())
        } catch {
            Logger.omlxStatus.error("Polling not started; server credentials are unavailable.")
            connectionPhase = .offline
            lastFailureMessage = "Server credentials are unavailable."
            return
        }

        connectionPhase = .offline
        activityTask = Task { [weak self] in
            await self?.runLoop(target: .activity, api: api)
        }
        statsTask = Task { [weak self] in
            await self?.runLoop(target: .stats, api: api)
        }
        deviceInfoTask = Task { [weak self] in
            await self?.fetchDeviceInfoOnce(api: api)
        }
    }

    /// Switches the statistics window and restarts polling so the new
    /// scope's data arrives on the next tick. No-op when unchanged.
    func setStatsScope(_ scope: StatsScope) {
        guard scope != statsScope else { return }
        statsScope = scope
        restart()
    }

    /// Cancels both polling loops and the hardware fetch. Safe to call when
    /// nothing is running.
    func stop() {
        activityTask?.cancel()
        statsTask?.cancel()
        deviceInfoTask?.cancel()
        activityTask = nil
        statsTask = nil
        deviceInfoTask = nil
    }

    // MARK: - Polling loops

    /// Fetches the static hardware description once. Failures are quiet:
    /// reachability is owned by the polling loops, and hardware info is
    /// auxiliary, so it never moves `connectionPhase`.
    private func fetchDeviceInfoOnce(api: any OMLXAdminAPI) async {
        do {
            let dto = try await api.fetchDeviceInfo()
            guard !Task.isCancelled else { return }
            deviceInfo = DeviceInfo(dto: dto)
        } catch is CancellationError {
            // Superseded by a newer restart.
        } catch {
            let message = (error as? OMLXAdminError)?.statusMessage
                ?? "Device info unavailable."
            Logger.omlxStatus.debug("Device info skipped: \(message, privacy: .private)")
        }
    }

    private enum PollTarget {
        case activity
        case stats
    }

    private func runLoop(target: PollTarget, api: any OMLXAdminAPI) async {
        while !Task.isCancelled {
            var nextInterval: TimeInterval
            do {
                switch target {
                case .activity:
                    apply(activity: try await api.fetchActivity())
                case .stats:
                    apply(stats: try await api.fetchStats(scope: statsScope))
                }
                nextInterval = target == .activity
                    ? pollingInterval()
                    : statsInterval
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                recordFailure(error)
                nextInterval = failureBackoff
            }
            guard await sleepOrCancelled(nextInterval) else { return }
        }
    }

    /// Sleeps for `interval`, returning false if the task was cancelled.
    private func sleepOrCancelled(_ interval: TimeInterval) async -> Bool {
        do {
            try await sleep(max(0, interval))
            return !Task.isCancelled
        } catch {
            return false
        }
    }

    // MARK: - State application

    private func apply(activity dto: ServerActivityDTO) {
        connectionPhase = .online
        lastFailureMessage = nil
        snapshot = ServerSnapshot(
            stats: snapshot?.stats,
            activity: ServerActivity(dto: dto),
            updatedAt: .now
        )
    }

    private func apply(stats dto: ServerStatsDTO) {
        connectionPhase = .online
        lastFailureMessage = nil
        snapshot = ServerSnapshot(
            stats: ServerStats(dto: dto),
            activity: snapshot?.activity,
            updatedAt: .now
        )
    }

    private func recordFailure(_ error: any Error) {
        if case OMLXAdminError.unauthorized = error {
            connectionPhase = .unauthorized
        } else {
            connectionPhase = .offline
        }
        let message = (error as? OMLXAdminError)?.statusMessage
            ?? "Can't reach the server."
        lastFailureMessage = message
        Logger.omlxStatus.debug("Polling failed: \(message, privacy: .private)")
    }
}