import Foundation

// ════════════════════════════════════════════════════════════════════════
// ⚠️  TEMPORARY DEBUG SUPPORT — REMOVE SOON  ⚠️
//
// Appends eleven non-functioning servers to the fleet list so the bar
// layouts can be tested against an overflowing fleet (12 servers total).
// The `.invalid` TLD is guaranteed by RFC 2606 never to resolve, so each
// debug monitor stays permanently offline and never reaches a real
// endpoint.
//
// TO REMOVE: delete this file and the `#if DEBUG` block it introduces in
// `AppDelegate.applicationDidFinishLaunching` (see commit
// "TEMP: debug fleet" — `git revert` removes both).
//
// Behavior notes while it exists:
// - Debug servers appear in the bar, dropdown, floating grid, and the
//   settings list, but `setServers` strips them on write, so saving
//   settings never persists them into UserDefaults.
// - Removing a debug server in settings has no effect (the read
//   re-appends it); quit and relaunch is the way to drop them all.
// ════════════════════════════════════════════════════════════════════════

#if DEBUG

/// The eleven fake servers. Ids are stable and clearly prefixed so they
/// can never collide with real config ids; names vary in length to shake
/// out pill-width and row-balancing layouts.
enum DebugFleetServers {
    private static func makeServer(
        id: String,
        host: String,
        customName: String
    ) -> ServerConfig? {
        guard let url = URL(string: "https://\(host).invalid") else { return nil }
        return ServerConfig(id: id, endpointURL: url, customName: customName)
    }

    static let servers: [ServerConfig] = [
        makeServer(id: "debug-fleet-1", host: "debug-alpha", customName: "Debug Alpha"),
        makeServer(id: "debug-fleet-2", host: "debug-bravo", customName: "debug-bravo-02.local"),
        makeServer(id: "debug-fleet-3", host: "debug-charlie", customName: "Debug Charlie Lab Station"),
        makeServer(id: "debug-fleet-4", host: "debug-delta", customName: "delta"),
        makeServer(id: "debug-fleet-5", host: "debug-echo", customName: "Debug Echo Fleet Node 05"),
        makeServer(id: "debug-fleet-6", host: "debug-foxtrot", customName: "fox"),
        makeServer(id: "debug-fleet-7", host: "debug-golf", customName: "Golf"),
        makeServer(id: "debug-fleet-8", host: "debug-hotel", customName: "hotel-gpu-cluster-west.local"),
        makeServer(id: "debug-fleet-9", host: "debug-india", customName: "India Rack 9"),
        makeServer(id: "debug-fleet-10", host: "debug-juliet", customName: "jl"),
        makeServer(id: "debug-fleet-11", host: "debug-kilo", customName: "Debug Kilo Inference Box"),
    ].compactMap { $0 }

    static let ids: Set<String> = Set(servers.map(\.id))
}

/// Decorates the real configuration store: every read sees the real
/// servers plus the debug fleet; every write strips the debug fleet
/// first, so nothing fake can ever be persisted. All other settings
/// forward untouched.
struct DebugFleetConfigurationStore: ServerConfigurationStore {
    private let wrapped: UserDefaultsConfigurationStore

    init(wrapping store: UserDefaultsConfigurationStore) {
        wrapped = store
    }

    var servers: [ServerConfig] {
        wrapped.servers + DebugFleetServers.servers
    }

    func setServers(_ servers: [ServerConfig]) {
        wrapped.setServers(servers.filter { !DebugFleetServers.ids.contains($0.id) })
    }

    var selectedServerID: String? { wrapped.selectedServerID }

    func setSelectedServerID(_ id: String?) {
        wrapped.setSelectedServerID(id)
    }

    var pollingInterval: TimeInterval { wrapped.pollingInterval }

    func setPollingInterval(_ interval: TimeInterval) {
        wrapped.setPollingInterval(interval)
    }

    var menuBarMetric: MenuBarMetric { wrapped.menuBarMetric }

    func setMenuBarMetric(_ metric: MenuBarMetric) {
        wrapped.setMenuBarMetric(metric)
    }

    var windowPlacement: WindowPlacement { wrapped.windowPlacement }

    func setWindowPlacement(_ placement: WindowPlacement) {
        wrapped.setWindowPlacement(placement)
    }

    var topBarPosition: BarWindowPosition? { wrapped.topBarPosition }

    var sideBarPosition: BarWindowPosition? { wrapped.sideBarPosition }

    func setTopBarPosition(_ position: BarWindowPosition?) {
        wrapped.setTopBarPosition(position)
    }

    func setSideBarPosition(_ position: BarWindowPosition?) {
        wrapped.setSideBarPosition(position)
    }

    var topBarRowCount: Int { wrapped.topBarRowCount }

    var sideBarRowCount: Int { wrapped.sideBarRowCount }

    func setTopBarRowCount(_ rows: Int) {
        wrapped.setTopBarRowCount(rows)
    }

    func setSideBarRowCount(_ rows: Int) {
        wrapped.setSideBarRowCount(rows)
    }
}

#endif