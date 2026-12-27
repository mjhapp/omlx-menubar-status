import Foundation

@testable import OMLXMenubarStatus

// MARK: - API mocks

/// Programmable `OMLXAdminAPI` double. Handlers may throw; call counts are
/// recorded for loop assertions.
final class MockOMLXAdminAPI: OMLXAdminAPI, @unchecked Sendable {
    private let lock = NSLock()
    private var statsHandler: (@Sendable (StatsScope) throws -> ServerStatsDTO)?
    private var activityHandler: (@Sendable () throws -> ServerActivityDTO)?
    private var deviceInfoHandler: (@Sendable () throws -> DeviceInfoDTO)?
    private var statsCalls = 0
    private var activityCalls = 0
    private var deviceInfoCalls = 0
    private var recordedScopes: [StatsScope] = []

    var statsCallCount: Int { lock.withLock { statsCalls } }
    var activityCallCount: Int { lock.withLock { activityCalls } }
    var deviceInfoCallCount: Int { lock.withLock { deviceInfoCalls } }
    /// Every scope passed to `fetchStats`, in call order.
    var recordedStatsScopes: [StatsScope] { lock.withLock { recordedScopes } }

    func setStatsHandler(
        _ handler: @escaping @Sendable (StatsScope) throws -> ServerStatsDTO
    ) {
        lock.withLock { statsHandler = handler }
    }

    func setActivityHandler(_ handler: @escaping @Sendable () throws -> ServerActivityDTO) {
        lock.withLock { activityHandler = handler }
    }

    func setDeviceInfoHandler(_ handler: @escaping @Sendable () throws -> DeviceInfoDTO) {
        lock.withLock { deviceInfoHandler = handler }
    }

    func fetchStats(scope: StatsScope) async throws -> ServerStatsDTO {
        let handler = lock.withLock {
            statsCalls += 1
            recordedScopes.append(scope)
            return statsHandler
        }
        guard let handler else {
            throw OMLXAdminError.transport("No stats handler configured.")
        }
        return try handler(scope)
    }

    func fetchActivity() async throws -> ServerActivityDTO {
        let handler = lock.withLock {
            activityCalls += 1
            return activityHandler
        }
        guard let handler else {
            throw OMLXAdminError.transport("No activity handler configured.")
        }
        return try handler()
    }

    func fetchDeviceInfo() async throws -> DeviceInfoDTO {
        let handler = lock.withLock {
            deviceInfoCalls += 1
            return deviceInfoHandler
        }
        guard let handler else {
            throw OMLXAdminError.transport("No device-info handler configured.")
        }
        return try handler()
    }
}

/// In-memory `APIKeyStore` double.
final class MockAPIKeyStore: APIKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var key: String?

    func currentKey() throws -> String? { lock.withLock { key } }
    func save(_ key: String) throws { lock.withLock { self.key = key } }
    func delete() throws { lock.withLock { key = nil } }
}

/// In-memory `ServerAPIKeyStoreFactory` handing out namespaced doubles.
final class MockServerAPIKeyStoreFactory: ServerAPIKeyStoreFactory, @unchecked Sendable {
    private let lock = NSLock()
    private var stores: [String: MockAPIKeyStore] = [:]

    func keyStore(for serverID: String) -> any APIKeyStore {
        lock.withLock {
            if let existing = stores[serverID] { return existing }
            let made = MockAPIKeyStore()
            stores[serverID] = made
            return made
        }
    }

    /// The per-server stores handed out so far, for assertions.
    func keyStoreIfExists(for serverID: String) -> MockAPIKeyStore? {
        lock.withLock { stores[serverID] }
    }
}

/// In-memory `ServerConfigurationStore` double.
final class MockConfigurationStore: ServerConfigurationStore, @unchecked Sendable {
    private let lock = NSLock()
    private var storedServers: [ServerConfig] = []
    private var storedSelectedID: String?
    private var storedInterval: TimeInterval = 2
    private var storedMetric: MenuBarMetric = .off
    private var storedAppearance: AppAppearance = .system
    private var storedPlacement: WindowPlacement = .menuBar

    var servers: [ServerConfig] { lock.withLock { storedServers } }
    func setServers(_ servers: [ServerConfig]) {
        lock.withLock { self.storedServers = servers }
    }

    var selectedServerID: String? { lock.withLock { storedSelectedID } }
    func setSelectedServerID(_ id: String?) {
        lock.withLock { storedSelectedID = id }
    }

    var pollingInterval: TimeInterval { lock.withLock { storedInterval } }
    var menuBarMetric: MenuBarMetric { lock.withLock { storedMetric } }

    func setPollingInterval(_ interval: TimeInterval) {
        lock.withLock { storedInterval = interval }
    }
    func setMenuBarMetric(_ metric: MenuBarMetric) {
        lock.withLock { storedMetric = metric }
    }

    var appAppearance: AppAppearance { lock.withLock { storedAppearance } }
    func setAppAppearance(_ appearance: AppAppearance) {
        lock.withLock { storedAppearance = appearance }
    }

    var windowPlacement: WindowPlacement { lock.withLock { storedPlacement } }
    func setWindowPlacement(_ placement: WindowPlacement) {
        lock.withLock { storedPlacement = placement }
    }

    private var storedTopBarPosition: BarWindowPosition?
    private var storedSideBarPosition: BarWindowPosition?
    var topBarPosition: BarWindowPosition? { lock.withLock { storedTopBarPosition } }
    func setTopBarPosition(_ position: BarWindowPosition?) {
        lock.withLock { storedTopBarPosition = position }
    }
    var sideBarPosition: BarWindowPosition? { lock.withLock { storedSideBarPosition } }
    func setSideBarPosition(_ position: BarWindowPosition?) {
        lock.withLock { storedSideBarPosition = position }
    }

    private var storedTopRowCount = 1
    private var storedSideRowCount = 1
    var topBarRowCount: Int { lock.withLock { storedTopRowCount } }
    func setTopBarRowCount(_ rows: Int) {
        lock.withLock { storedTopRowCount = max(1, rows) }
    }
    var sideBarRowCount: Int { lock.withLock { storedSideRowCount } }
    func setSideBarRowCount(_ rows: Int) {
        lock.withLock { storedSideRowCount = max(1, rows) }
    }

    /// Test convenience for the single-server era: reads and writes the
    /// first server's endpoint. Setting nil removes it.
    var endpointURL: URL? {
        get { lock.withLock { storedServers.first?.endpointURL } }
        set {
            lock.withLock {
                if let newValue {
                    if storedServers.isEmpty {
                        storedServers = [ServerConfig(endpointURL: newValue)]
                    } else {
                        storedServers[0].endpointURL = newValue
                    }
                } else if !storedServers.isEmpty {
                    storedServers.removeFirst()
                }
            }
        }
    }
}

// MARK: - Time mocks

/// Records sleep intervals and never actually waits.
final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [TimeInterval] = []

    var sleeps: [TimeInterval] { lock.withLock { recorded } }

    /// Returns the `StatusMonitor` sleep seam, recording every interval.
    func makeSleep() -> @Sendable (TimeInterval) async throws -> Void {
        { interval in
            self.lock.withLock { self.recorded.append(interval) }
        }
    }
}

/// In-memory `LoginItemAccess` double.
final class MockLoginItemAccess: LoginItemAccess, @unchecked Sendable {
    private let lock = NSLock()
    private var enabled: Bool
    private var failure: Error?

    init(enabled: Bool = false, failure: Error? = nil) {
        self.enabled = enabled
        self.failure = failure
    }

    var isEnabled: Bool { lock.withLock { enabled } }

    func setEnabled(_ enabled: Bool) throws {
        if let failure { throw failure }
        lock.withLock { self.enabled = enabled }
    }
}

/// `AppUpdating` double that records how many checks were requested.
@MainActor
final class MockAppUpdating: AppUpdating {
    private(set) var checkCount = 0

    func checkForUpdates() {
        checkCount += 1
    }
}

/// `AppearanceControl` double that records every application.
@MainActor
final class MockAppearanceControl: AppearanceControl {
    private(set) var applied: [AppAppearance] = []

    func apply(_ appearance: AppAppearance) {
        applied.append(appearance)
    }
}

/// Lock-protected counter for "fail the first N calls" test scripts.
final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func incrementAndGet() -> Int {
        lock.withLock {
            count += 1
            return count
        }
    }

    var value: Int { lock.withLock { count } }
}