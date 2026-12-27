#if DEBUG
import Foundation

/// Sample domain state for SwiftUI previews. Built by decoding compact
/// JSON through the app's own decoder, so previews also exercise mapping.
enum PreviewSamples {
    static let busySnapshot: ServerSnapshot = {
        let statsJSON = #"""
        {
          "total_requests": 1523,
          "total_prompt_tokens": 987654,
          "total_completion_tokens": 246913,
          "total_cached_tokens": 512345,
          "total_tokens_served": 1234567,
          "cache_efficiency": 41.5,
          "avg_prefill_tps": 812.5,
          "avg_generation_tps": 42.1,
          "uptime_seconds": 3661.5,
          "runtime_cache": {
            "total_size_bytes": 13314398617,
            "total_num_files": 312,
            "disk_max_bytes": 53687091200
          },
          "engines": {
            "mlx": {"name": "mlx", "version": "0.31.1", "commit": "abc1234"},
            "mlx-lm": {"name": "mlx-lm", "version": "0.30.2"}
          }
        }
        """#
        let activityJSON = #"""
        {
          "active_models": {
            "models": [
              {
                "id": "Qwen3-8B-4bit",
                "active_requests": 1,
                "waiting_requests": 0,
                "estimated_size": 4650000000,
                "estimated_size_formatted": "4.7GB",
                "actual_size": 4650000000,
                "actual_size_formatted": "4.7GB",
                "generating": [
                  {
                    "request_id": "g1",
                    "generated_tokens": 512,
                    "tokens_per_second": 41,
                    "prompt_tokens": 256,
                    "max_tokens": 4096
                  }
                ],
                "prefilling": [],
                "waiting": [],
                "activities": [],
                "idle_seconds": 0
              },
              {
                "id": "Embedder",
                "pinned": true,
                "active_requests": 0,
                "waiting_requests": 0,
                "activities": [
                  {"kind": "embed", "detail": "batch 4", "elapsed_seconds": 0.3}
                ],
                "idle_seconds": null
              }
            ],
            "model_memory_used": 31501724030,
            "model_memory_max": 88573582832,
            "memory_pressure": {"enabled": true, "pressure_level": "ok"},
            "total_active_requests": 1,
            "total_waiting_requests": 0
          }
        }
        """#
        let stats = (try? OMLXJSON.makeDecoder()
            .decode(ServerStatsDTO.self, from: Data(statsJSON.utf8)))
            .map { ServerStats(dto: $0) }
        let activity = (try? OMLXJSON.makeDecoder()
            .decode(ServerActivityDTO.self, from: Data(activityJSON.utf8)))
            .map { ServerActivity(dto: $0) }
        return ServerSnapshot(stats: stats, activity: activity, updatedAt: .now)
    }()

    static var busyModel: ModelActivity {
        busySnapshot.activity?.models.first ?? ModelActivity(
            id: "preview",
            phase: .idle,
            isPinned: false,
            isLoading: false,
            activeRequests: 0,
            waitingRequests: 0,
            idleSeconds: nil,
            prefill: nil,
            generation: nil,
            engineActivities: []
        )
    }

    static var idleModel: ModelActivity {
        ModelActivity(
            id: "Qwen3-8B-4bit",
            phase: .idle,
            isPinned: false,
            isLoading: false,
            activeRequests: 0,
            waitingRequests: 0,
            idleSeconds: 754,
            prefill: nil,
            generation: nil,
            engineActivities: [],
            sizeLabel: "4.7GB",
            ttlRemainingSeconds: 240
        )
    }

    static var loadingModel: ModelActivity {
        ModelActivity(
            id: "Qwen3-8B-4bit",
            phase: .idle,
            isPinned: false,
            isLoading: true,
            activeRequests: 0,
            waitingRequests: 0,
            idleSeconds: nil,
            prefill: nil,
            generation: nil,
            engineActivities: [],
            sizeLabel: "4.7GB",
            loading: ModelLoadProgress(
                elapsedSeconds: 12,
                estimatedTotalSeconds: 40,
                remainingSeconds: 28
            )
        )
    }

    static var pinnedModel: ModelActivity {
        ModelActivity(
            id: "Embedder",
            phase: .idle,
            isPinned: true,
            isLoading: false,
            activeRequests: 0,
            waitingRequests: 0,
            idleSeconds: 12_400,
            prefill: nil,
            generation: nil,
            engineActivities: [],
            sizeLabel: "0.6GB"
        )
    }
}

/// In-memory configuration for previews.
final class PreviewConfigurationStore: ServerConfigurationStore {
    private let serverList: [ServerConfig]

    init(servers: [ServerConfig]? = nil) {
        if let servers {
            serverList = servers
            return
        }
        let url = URL(string: "http://192.168.1.20:8000")
            ?? URL(string: "http://localhost:8000")
            ?? URL(fileURLWithPath: "/")
        serverList = [ServerConfig(endpointURL: url)]
    }

    var servers: [ServerConfig] { serverList }
    func setServers(_ servers: [ServerConfig]) {}
    var selectedServerID: String? { nil }
    func setSelectedServerID(_ id: String?) {}
    var pollingInterval: TimeInterval { 2 }
    var menuBarMetric: MenuBarMetric { .off }
    var appAppearance: AppAppearance { .system }
    var windowPlacement: WindowPlacement { .menuBar }
    var topBarPosition: BarWindowPosition? { nil }
    var sideBarPosition: BarWindowPosition? { nil }
    func setPollingInterval(_ interval: TimeInterval) {}
    func setMenuBarMetric(_ metric: MenuBarMetric) {}
    func setAppAppearance(_ appearance: AppAppearance) {}
    func setWindowPlacement(_ placement: WindowPlacement) {}
    func setTopBarPosition(_ position: BarWindowPosition?) {}
    func setSideBarPosition(_ position: BarWindowPosition?) {}
    var topBarRowCount: Int { 1 }
    var sideBarRowCount: Int { 1 }
    func setTopBarRowCount(_ rows: Int) {}
    func setSideBarRowCount(_ rows: Int) {}
}

/// In-memory key store for previews.
struct PreviewAPIKeyStore: APIKeyStore {
    func currentKey() throws -> String? { "preview-key" }
    func save(_ key: String) throws {}
    func delete() throws {}
}

/// Per-server key store factory for previews.
struct PreviewServerKeyStoreFactory: ServerAPIKeyStoreFactory {
    func keyStore(for serverID: String) -> any APIKeyStore { PreviewAPIKeyStore() }
}

/// Monitor reloader double for previews.
@MainActor
final class PreviewMonitorReloader: MonitorReloader {
    func restart() {}
}

/// Update checker double for previews; the button is inert.
@MainActor
final class PreviewAppUpdating: AppUpdating {
    func checkForUpdates() {}
}

/// Previews never poll; they render seeded state.
@MainActor
enum PreviewMonitors {
    static let notConfigured = make(
        snapshot: ServerSnapshot(stats: nil, activity: nil, updatedAt: .now),
        phase: .notConfigured
    )

    static let offline = make(
        snapshot: ServerSnapshot(stats: nil, activity: nil, updatedAt: .now),
        phase: .offline
    )

    static let busy = make(
        snapshot: PreviewSamples.busySnapshot,
        phase: .online,
        deviceInfo: DeviceInfo(
            chipName: "M5", chipVariant: "Max", memoryGb: 64, gpuCores: 40
        )
    )

    static func make(
        snapshot: ServerSnapshot,
        phase: ConnectionPhase,
        deviceInfo: DeviceInfo? = nil
    ) -> StatusMonitor {
        StatusMonitor(
            apiKeyStore: PreviewAPIKeyStore(),
            endpoint: { URL(string: "http://192.168.1.20:8000") },
            pollingInterval: { 2 },
            makeAPI: { _, _ in
                throw OMLXAdminError.transport("Preview monitors do not poll.")
            },
            sleep: { _ in },
            initialState: (snapshot: snapshot, phase: phase),
            initialDeviceInfo: deviceInfo
        )
    }
}

/// Previews of the fleet-driven dashboard: seeded coordinators for one
/// server, a healthy fleet, and a mixed fleet with an offline member.
@MainActor
enum PreviewFleets {
    static let notConfigured = makeCoordinator(servers: [], monitor: PreviewMonitors.notConfigured)

    static let offline = makeCoordinator(
        servers: [server()], monitor: PreviewMonitors.offline
    )

    static let single = makeCoordinator(servers: [server()], monitor: PreviewMonitors.busy)

    static let busy = makeCoordinator(
        servers: [
            server("xcalibur"),
            server("mac-mini-01.local", customName: "Lab box"),
            server("192.168.1.31"),
        ],
        monitor: PreviewMonitors.busy
    )

    static let mixed = makeCoordinator(
        servers: [
            server("xcalibur"),
            server("mac-mini-01.local"),
            server("stale-gpu-02"),
        ],
        monitors: [PreviewMonitors.busy, PreviewMonitors.busy, PreviewMonitors.offline]
    )

    /// A preview server config, for settings and fleet previews.
    static func server(
        _ host: String = "192.168.1.20",
        customName: String? = nil
    ) -> ServerConfig {
        let url = URL(string: "http://\(host):8000")
            ?? URL(string: "http://localhost:8000")
            ?? URL(fileURLWithPath: "/")
        return ServerConfig(endpointURL: url, customName: customName)
    }

    private static func makeCoordinator(
        servers: [ServerConfig],
        monitor: StatusMonitor
    ) -> FleetCoordinator {
        makeCoordinator(
            servers: servers,
            monitors: Array(repeating: monitor, count: servers.count)
        )
    }

    private static func makeCoordinator(
        servers: [ServerConfig],
        monitors: [StatusMonitor]
    ) -> FleetCoordinator {
        let coordinator = FleetCoordinator(
            configurationStore: PreviewConfigurationStore(servers: servers),
            keyStoreFactory: PreviewServerKeyStoreFactory()
        )
        coordinator.adopt(
            entries: zip(servers, monitors).map {
                ServerEntry(config: $0.0, monitor: $0.1)
            }
        )
        return coordinator
    }
}
#endif