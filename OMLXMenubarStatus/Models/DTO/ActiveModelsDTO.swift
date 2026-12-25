import Foundation

/// Wire shape shared by `/admin/api/stats` and `/admin/api/activity`:
/// loaded models plus server-wide memory and queue totals.
struct ActiveModelsDTO: Codable, Sendable, Equatable {
    var models: [ActiveModelDTO]?
    var modelMemoryUsed: Int?
    var modelMemoryMax: Int?
    var memoryPressure: MemoryPressureDTO?
    var totalActiveRequests: Int?
    var totalWaitingRequests: Int?
}

/// One loaded (or loading) model with its live request rows.
struct ActiveModelDTO: Codable, Sendable, Equatable {
    var id: String?
    var pinned: Bool?
    var isLoading: Bool?
    var activeRequests: Int?
    var waitingRequests: Int?
    var idleSeconds: Double?
    var waiting: [WaitingRequestDTO]?
    var prefilling: [PrefillRequestDTO]?
    var generating: [GeneratingRequestDTO]?
    /// Engine-reported activity for engines without an oMLX scheduler.
    var activities: [EngineActivityDTO]?
    /// Weight size in bytes, plus the server-formatted display string.
    var estimatedSize: Int?
    var estimatedSizeFormatted: String?
    var actualSize: Int?
    var actualSizeFormatted: String?
    /// Seconds until an unpinned model unloads from memory; null when pinned.
    var ttlRemainingSeconds: Double?
    /// Server-computed load progress, present only while `isLoading`.
    var loadingElapsedSeconds: Double?
    var loadingEstimatedSeconds: Double?
    var loadingRemainingSecondsEstimate: Double?
}

struct WaitingRequestDTO: Codable, Sendable, Equatable {
    var requestId: String?
    var queuePosition: Int?
    var elapsedSeconds: Double?
    var promptTokens: Int?
}

struct PrefillRequestDTO: Codable, Sendable, Equatable {
    var requestId: String?
    var processed: Int?
    var total: Int?
    var speed: Double?
    var eta: Double?
    var elapsed: Double?
    /// For example "via M5max" while a Prefill Accelerator helps.
    var detail: String?
}

struct GeneratingRequestDTO: Codable, Sendable, Equatable {
    var requestId: String?
    var elapsedSeconds: Double?
    var generatedTokens: Int?
    var tokensPerSecond: Double?
    var lastActivityAgeSeconds: Double?
    var promptTokens: Int?
    var maxTokens: Int?
}

struct EngineActivityDTO: Codable, Sendable, Equatable {
    var kind: String?
    var detail: String?
    var elapsedSeconds: Double?
}

struct MemoryPressureDTO: Codable, Sendable, Equatable {
    var enabled: Bool?
    var currentBytes: Int?
    var softBytes: Int?
    var hardBytes: Int?
    /// For example "ok". Unknown levels stay verbatim.
    var pressureLevel: String?
}
