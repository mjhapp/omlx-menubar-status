import Foundation

/// Point-in-time view of the server, assembled from the two polled endpoints.
struct ServerSnapshot: Equatable, Sendable {
    var stats: ServerStats?
    var activity: ServerActivity?
    var updatedAt: Date
}

/// App-facing serving statistics (session or all-time scope).
struct ServerStats: Equatable, Sendable {
    var totalRequests: Int?
    var promptTokens: Int?
    var completionTokens: Int?
    var cachedTokens: Int?
    var tokensServed: Int?
    /// Percent 0...100.
    var cacheEfficiency: Double?
    var averagePrefillTokensPerSecond: Double?
    var averageGenerationTokensPerSecond: Double?
    var uptimeSeconds: Double?
    var totalActiveRequests: Int?
    var totalWaitingRequests: Int?
    var memory: MemoryUsage?
    var ssdCache: SSDCacheUsage?
    var engines: [EngineInfo] = []
}

/// Aggregate SSD prefix-cache footprint.
struct SSDCacheUsage: Equatable, Sendable {
    var totalBytes: Int?
    var totalFiles: Int?
    /// Configured budget; nil when the server reports none.
    var diskMaxBytes: Int?
    var isUnavailable: Bool
}

/// One installed inference engine package.
struct EngineInfo: Equatable, Sendable, Identifiable {
    /// Package name, e.g. "mlx-lm".
    var id: String
    var version: String?
    var commit: String?
}

/// Static hardware description of the server's machine, fetched once.
struct DeviceInfo: Equatable, Sendable {
    var chipName: String?
    var chipVariant: String?
    var memoryGb: Int?
    var gpuCores: Int?

    /// "M5 Max · 40-core GPU · 64 GB"; nil when nothing is known.
    var summaryLabel: String? {
        var chip = chipName ?? ""
        if let chipVariant, !chipVariant.isEmpty, chipVariant != "Base" {
            chip += " \(chipVariant)"
        }
        var parts: [String] = []
        if !chip.isEmpty { parts.append(chip) }
        if let gpuCores { parts.append("\(gpuCores)-core GPU") }
        if let memoryGb { parts.append("\(memoryGb) GB") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// App-facing live activity for loaded models.
struct ServerActivity: Equatable, Sendable {
    var models: [ModelActivity]
    var totalActiveRequests: Int?
    var totalWaitingRequests: Int?
    var memory: MemoryUsage?
    /// Sum of the instantaneous token rates across every generating request,
    /// nil when nothing generates. Computed while mapping so it covers all
    /// batch rows, not just the leading row each model keeps for display.
    var liveGenerationRate: Double? = nil
}

struct ModelActivity: Equatable, Sendable, Identifiable {
    var id: String
    var phase: ModelPhase
    var isPinned: Bool
    var isLoading: Bool
    var activeRequests: Int
    var waitingRequests: Int
    var idleSeconds: Double?
    /// Most recent prefill row, if any.
    var prefill: PrefillProgress?
    /// Most recent generating row, if any.
    var generation: GenerationProgress?
    /// Engine-reported activity rows (non-scheduler engines).
    var engineActivities: [EngineActivity]
    /// Concurrent prefill rows; batch serving runs several at once.
    var prefillCount: Int = 0
    /// Concurrent generating rows; batch serving runs several at once.
    var generatingCount: Int = 0
    /// Longest-waiting request's elapsed seconds, for the queue caption.
    var longestWaitSeconds: Double? = nil
    /// Queue position of the longest-waiting request.
    var longestWaitPosition: Int? = nil
    /// Server-formatted weight size, for example "4.3GB".
    var sizeLabel: String? = nil
    /// Seconds until an unpinned model unloads from memory.
    var ttlRemainingSeconds: Double? = nil
    /// Load progress while loading, when the server has an estimate.
    var loading: ModelLoadProgress? = nil
}

/// Server-estimated model load progress and time to ready.
struct ModelLoadProgress: Equatable, Sendable {
    var elapsedSeconds: Double?
    var estimatedTotalSeconds: Double?
    var remainingSeconds: Double?
}

/// What a model is doing right now, highest priority first.
enum ModelPhase: Equatable, Sendable {
    case prefilling
    case generating
    /// Engine-reported activity with no scheduler rows.
    case running
    case waiting
    case idle
}

struct PrefillProgress: Equatable, Sendable {
    var processedTokens: Int?
    var totalTokens: Int?
    var tokensPerSecond: Double?
    var etaSeconds: Double?
    var elapsedSeconds: Double?
    var detail: String?
}

struct GenerationProgress: Equatable, Sendable {
    var generatedTokens: Int?
    var tokensPerSecond: Double?
    var elapsedSeconds: Double?
    var promptTokens: Int?
    var maxTokens: Int?
    /// Seconds since the request last emitted a token.
    var lastActivityAgeSeconds: Double? = nil

    /// True once the server reports no token output for several seconds.
    var isStalled: Bool {
        guard let age = lastActivityAgeSeconds else { return false }
        return age > Self.stallThresholdSeconds
    }

    static let stallThresholdSeconds: TimeInterval = 5
}

struct EngineActivity: Equatable, Sendable {
    var kind: String?
    var detail: String?
    var elapsedSeconds: Double?
}

struct MemoryUsage: Equatable, Sendable {
    var usedBytes: Int?
    var maxBytes: Int?
    /// For example "ok". Unknown levels stay verbatim.
    var pressureLevel: String?
    /// Server-configured memory pressure thresholds, when reported.
    var softBytes: Int? = nil
    var hardBytes: Int? = nil
}

/// High-level reachability and auth state, as shown in the menu bar.
enum ConnectionPhase: Equatable, Sendable {
    case notConfigured
    case offline
    case unauthorized
    case online
}
