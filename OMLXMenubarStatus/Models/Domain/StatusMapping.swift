import Foundation

// MARK: - Stats

extension ServerStats {
    init(dto: ServerStatsDTO) {
        totalRequests = dto.totalRequests
        promptTokens = dto.totalPromptTokens
        completionTokens = dto.totalCompletionTokens
        cachedTokens = dto.totalCachedTokens
        tokensServed = dto.totalTokensServed
        cacheEfficiency = dto.cacheEfficiency
        averagePrefillTokensPerSecond = dto.avgPrefillTps
        averageGenerationTokensPerSecond = dto.avgGenerationTps
        uptimeSeconds = dto.uptimeSeconds
        totalActiveRequests = dto.activeModels?.totalActiveRequests
        totalWaitingRequests = dto.activeModels?.totalWaitingRequests
        memory = dto.activeModels.flatMap { MemoryUsage(activeModels: $0) }
        if let cache = dto.runtimeCache {
            ssdCache = SSDCacheUsage(
                totalBytes: cache.totalSizeBytes,
                totalFiles: cache.totalNumFiles,
                diskMaxBytes: cache.diskMaxBytes,
                isUnavailable: cache.ssdCacheUnavailable ?? false
            )
        }
        engines = (dto.engines ?? [:])
            .map { key, value in
                EngineInfo(
                    id: value.name ?? key,
                    version: value.version,
                    commit: value.commit
                )
            }
            .sorted { $0.id < $1.id }
    }
}

extension ServerActivity {
    init(dto: ServerActivityDTO) {
        models = (dto.activeModels?.models ?? []).map(ModelActivity.init(dto:))
        totalActiveRequests = dto.activeModels?.totalActiveRequests
        totalWaitingRequests = dto.activeModels?.totalWaitingRequests
        memory = dto.activeModels.flatMap { MemoryUsage(activeModels: $0) }
        let rates = (dto.activeModels?.models ?? [])
            .flatMap { $0.generating ?? [] }
            .compactMap(\.tokensPerSecond)
        liveGenerationRate = rates.isEmpty ? nil : rates.reduce(0, +)
    }
}

// MARK: - Models

extension ModelActivity {
    init(dto: ActiveModelDTO) {
        id = dto.id ?? "unknown"
        isPinned = dto.pinned ?? false
        isLoading = dto.isLoading ?? false
        activeRequests = dto.activeRequests ?? 0
        // The server keeps the counter and the rows in sync; fall back to
        // the row count so a missing counter still surfaces the queue.
        waitingRequests = dto.waitingRequests ?? dto.waiting?.count ?? 0
        idleSeconds = dto.idleSeconds
        prefill = dto.prefilling?.first.map(PrefillProgress.init(dto:))
        generation = dto.generating?.first.map(GenerationProgress.init(dto:))
        engineActivities = (dto.activities ?? []).map(EngineActivity.init(dto:))
        prefillCount = dto.prefilling?.count ?? 0
        generatingCount = dto.generating?.count ?? 0
        if let longest = dto.waiting?.max(by: {
            ($0.elapsedSeconds ?? 0) < ($1.elapsedSeconds ?? 0)
        }) {
            longestWaitSeconds = longest.elapsedSeconds
            longestWaitPosition = longest.queuePosition
        }
        // The server only fills the size and load fields it can estimate;
        // prefer the actual size once the weights are on disk.
        sizeLabel = dto.actualSizeFormatted ?? dto.estimatedSizeFormatted
        ttlRemainingSeconds = dto.ttlRemainingSeconds
        if isLoading {
            loading = ModelLoadProgress(
                elapsedSeconds: dto.loadingElapsedSeconds,
                estimatedTotalSeconds: dto.loadingEstimatedSeconds,
                remainingSeconds: dto.loadingRemainingSecondsEstimate
            )
        }
        phase = Self.computePhase(
            prefill: prefill,
            generation: generation,
            engineActivities: engineActivities,
            waitingRequests: waitingRequests
        )
    }

    /// Priority mirrors the oMLX web dashboard: prefill beats generate,
    /// generate beats engine-reported activity, activity beats the queue.
    static func computePhase(
        prefill: PrefillProgress?,
        generation: GenerationProgress?,
        engineActivities: [EngineActivity],
        waitingRequests: Int
    ) -> ModelPhase {
        if prefill != nil { return .prefilling }
        if generation != nil { return .generating }
        if !engineActivities.isEmpty { return .running }
        if waitingRequests > 0 { return .waiting }
        return .idle
    }
}

// MARK: - Device info

extension DeviceInfo {
    init(dto: DeviceInfoDTO) {
        chipName = dto.chipName
        chipVariant = dto.chipVariant
        memoryGb = dto.memoryGb
        gpuCores = dto.gpuCores
    }
}

// MARK: - Rows

extension PrefillProgress {
    init(dto: PrefillRequestDTO) {
        processedTokens = dto.processed
        totalTokens = dto.total
        tokensPerSecond = dto.speed
        etaSeconds = dto.eta
        elapsedSeconds = dto.elapsed
        detail = dto.detail
    }
}

extension GenerationProgress {
    init(dto: GeneratingRequestDTO) {
        generatedTokens = dto.generatedTokens
        tokensPerSecond = dto.tokensPerSecond
        elapsedSeconds = dto.elapsedSeconds
        promptTokens = dto.promptTokens
        maxTokens = dto.maxTokens
        lastActivityAgeSeconds = dto.lastActivityAgeSeconds
    }
}

extension EngineActivity {
    init(dto: EngineActivityDTO) {
        kind = dto.kind
        detail = dto.detail
        elapsedSeconds = dto.elapsedSeconds
    }
}

extension MemoryUsage {
    /// Built from the `active_models` block: `model_memory_used`/`model_memory_max`
    /// drive the usage bar, `memory_pressure` supplies the level.
    init(activeModels: ActiveModelsDTO) {
        usedBytes = activeModels.modelMemoryUsed
        maxBytes = activeModels.modelMemoryMax
        pressureLevel = activeModels.memoryPressure?.pressureLevel
        softBytes = activeModels.memoryPressure?.softBytes
        hardBytes = activeModels.memoryPressure?.hardBytes
    }
}
