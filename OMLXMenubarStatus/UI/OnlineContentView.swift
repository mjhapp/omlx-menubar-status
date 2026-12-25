import SwiftUI

/// Live statistics, memory, and per-model activity, shown while connected.
struct OnlineContentView: View {
    let monitor: StatusMonitor

    private static let dash = "—"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            statsSection
            if let memory = monitor.snapshot?.activity?.memory
                ?? monitor.snapshot?.stats?.memory
            {
                memorySection(memory)
            }
            if let models = monitor.snapshot?.activity?.models, !models.isEmpty {
                modelsSection(models)
            }
            if let summary = monitor.deviceInfo?.summaryLabel {
                deviceFooter(summary)
            }
        }
    }

    // MARK: - Stats

    private static let cardColumns = [
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
        GridItem(.flexible(), spacing: DashboardTheme.spaceXS),
    ]

    private var statsSection: some View {
        let stats = monitor.snapshot?.stats
        let dash = Self.dash
        return VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            LazyVGrid(columns: Self.cardColumns, spacing: DashboardTheme.spaceXS) {
                ActivityCard(
                    requests: stats?.totalRequests.map(StatusFormat.tokens) ?? dash,
                    tokensServed: stats?.tokensServed.map(StatusFormat.tokens) ?? dash,
                    promptCompletion: Self.tokenPair(
                        stats?.promptTokens, completion: stats?.completionTokens
                    ),
                    activeWaiting: Self.queueText(
                        active: monitor.snapshot?.activity?.totalActiveRequests
                            ?? stats?.totalActiveRequests,
                        waiting: monitor.snapshot?.activity?.totalWaitingRequests
                            ?? stats?.totalWaitingRequests
                    ),
                    uptimeBadge: stats?.uptimeSeconds.map(StatusFormat.duration)
                )
                ThroughputCard(
                    averagePrefill: stats?.averagePrefillTokensPerSecond
                        .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash,
                    averageGeneration: stats?.averageGenerationTokensPerSecond
                        .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash,
                    uptime: stats?.uptimeSeconds.map(StatusFormat.duration) ?? dash,
                    engineState: "Ready"
                )
            }
            // Cache numbers stay flat rows until the KV Cache card lands.
            statRow("Cached tokens", stats?.cachedTokens.map(StatusFormat.tokens) ?? dash)
            statRow(
                "Cache efficiency",
                stats?.cacheEfficiency.map(StatusFormat.percent) ?? dash
            )
            if let cache = stats?.ssdCache {
                if cache.isUnavailable {
                    statRow("Cache (SSD)", "unavailable")
                } else {
                    statRow("Cache size", cache.totalBytes.map(StatusFormat.bytes) ?? dash)
                    statRow(
                        "Cache budget",
                        cache.diskMaxBytes.flatMap { $0 > 0 ? $0 : nil }
                            .map(StatusFormat.bytes) ?? dash
                    )
                    statRow("Cache files", cache.totalFiles.map(StatusFormat.tokens) ?? dash)
                }
            }
        }
    }

    private static func tokenPair(_ prompt: Int?, completion: Int?) -> String {
        guard let prompt, let completion else { return dash }
        return "\(StatusFormat.tokens(prompt)) / \(StatusFormat.tokens(completion))"
    }

    private static func queueText(active: Int?, waiting: Int?) -> String {
        guard let active, let waiting else { return dash }
        return "\(active) / \(waiting)"
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Memory

    private func memorySection(_ memory: MemoryUsage) -> some View {
        let usage = Self.memoryUsage(memory)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Model memory")
                    .foregroundStyle(.secondary)
                Spacer()
                if let usage {
                    Text(
                        "\(StatusFormat.bytes(usage.used)) of \(StatusFormat.bytes(usage.total))"
                    )
                    .monospacedDigit()
                } else if let pressure = memory.pressureLevel {
                    Text(pressure)
                        .foregroundStyle(.secondary)
                }
            }
            if let usage {
                ProgressView(value: usage.fraction)
                    .tint(Self.pressureTint(memory.pressureLevel))
                    .accessibilityLabel("Model memory used")
            }
            let thresholds = Self.thresholdText(memory)
            if let thresholds {
                Text(thresholds)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
            }
        }
    }

    /// Server pressure levels other than "ok" tint the usage bar.
    private static func pressureTint(_ level: String?) -> Color? {
        switch level {
        case nil, "ok": nil
        case "critical", "hard": .red
        default: .orange
        }
    }

    private static func thresholdText(_ memory: MemoryUsage) -> String? {
        let parts: [String] = [
            memory.softBytes.map { "Soft \(StatusFormat.bytes($0))" },
            memory.hardBytes.map { "Hard \(StatusFormat.bytes($0))" },
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func memoryUsage(
        _ memory: MemoryUsage
    ) -> (used: Int, total: Int, fraction: Double)? {
        guard let used = memory.usedBytes,
              let total = memory.maxBytes,
              total > 0
        else { return nil }
        return (used, total, min(1, Double(used) / Double(total)))
    }

    // MARK: - Models

    private func modelsSection(_ models: [ModelActivity]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Models")
                .font(.subheadline.weight(.semibold))
            ForEach(models) { model in
                ModelActivityRow(model: model)
            }
        }
    }

    /// Quiet one-liner describing the server's machine, fetched once.
    private func deviceFooter(_ summary: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "cpu")
                .accessibilityHidden(true)
            Text(summary)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Server hardware: \(summary)")
    }
}

#if DEBUG
#Preview("Online content") {
    OnlineContentView(monitor: PreviewMonitors.busy)
        .padding(12)
        .frame(width: 380)
        .preferredColorScheme(.dark)
}
#endif