import Foundation

/// Wire shape of `GET /admin/api/stats?scope=session|alltime`.
///
/// Only fields the app displays are declared; the endpoint returns more
/// (scheme/host/port), which Codable ignores. Every field is optional so
/// partial or older payloads still decode.
///
/// Security note: this endpoint has echoed the server's API key in plain
/// text on some oMLX versions. No key-like field is declared here, so it
/// is never decoded, stored, or logged by this app.
struct ServerStatsDTO: Codable, Sendable, Equatable {
    var totalRequests: Int?
    var totalPromptTokens: Int?
    var totalCompletionTokens: Int?
    var totalCachedTokens: Int?
    var totalTokensServed: Int?
    /// Percent 0...100, rounded to one decimal by the server.
    var cacheEfficiency: Double?
    var avgPrefillTps: Double?
    var avgGenerationTps: Double?
    var uptimeSeconds: Double?
    var activeModels: ActiveModelsDTO?
    /// SSD prefix-cache observability.
    var runtimeCache: RuntimeCacheDTO?
    /// Installed engine packages keyed by package name, e.g. "mlx-lm".
    var engines: [String: EngineInfoDTO]?
}

/// Aggregate SSD prefix-cache usage from the `runtime_cache` block.
struct RuntimeCacheDTO: Codable, Sendable, Equatable {
    var totalSizeBytes: Int?
    var totalNumFiles: Int?
    /// Configured cache budget; 0 or nil when unlimited.
    var diskMaxBytes: Int?
    var ssdCacheUnavailable: Bool?
}

/// One installed inference engine package from the `engines` block.
struct EngineInfoDTO: Codable, Sendable, Equatable {
    var name: String?
    var version: String?
    var commit: String?
}