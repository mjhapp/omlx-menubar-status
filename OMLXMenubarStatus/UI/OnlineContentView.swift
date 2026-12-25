import SwiftUI

/// Live statistics, memory, and per-model activity, shown while connected.
struct OnlineContentView: View {
    let monitor: StatusMonitor

    private static let dash = "—"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            rateBanner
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

    // MARK: - Live rate

    /// Prominent live readout above the scope picker: the summed
    /// instantaneous token rate across all generating requests.
    private var rateBanner: some View {
        let rate = monitor.snapshot?.activity?.liveGenerationRate
        return HStack(spacing: 8) {
            Image(systemName: rate == nil ? "bolt" : "bolt.fill")
                .foregroundStyle(rate == nil ? Color.secondary : .green)
                .accessibilityHidden(true)
            Text(rate.map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? Self.dash)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(rate == nil ? Color.secondary : .primary)
            Spacer(minLength: 8)
            Text(rate == nil ? "idle" : "generating")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            rate.map { "Live generation rate \(StatusFormat.tokensPerSecond($0)) tokens per second" }
                ?? "Not generating"
        )
    }

    // MARK: - Stats

    private var statsSection: some View {
        let stats = monitor.snapshot?.stats
        let dash = Self.dash
        return VStack(alignment: .leading, spacing: 6) {
            scopePicker
            statRow("Requests", stats?.totalRequests.map(StatusFormat.tokens) ?? dash)
            statRow(
                "Tokens served",
                stats?.tokensServed.map(StatusFormat.tokens) ?? dash
            )
            statRow(
                "Prompt / completion",
                Self.tokenPair(stats?.promptTokens, completion: stats?.completionTokens)
            )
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
            statRow(
                "Avg prefill",
                stats?.averagePrefillTokensPerSecond
                    .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash
            )
            statRow(
                "Avg generation",
                stats?.averageGenerationTokensPerSecond
                    .map { "\(StatusFormat.tokensPerSecond($0)) tok/s" } ?? dash
            )
            statRow("Uptime", stats?.uptimeSeconds.map(StatusFormat.duration) ?? dash)
            statRow(
                "Active / waiting",
                Self.queueText(
                    active: monitor.snapshot?.activity?.totalActiveRequests
                        ?? stats?.totalActiveRequests,
                    waiting: monitor.snapshot?.activity?.totalWaitingRequests
                        ?? stats?.totalWaitingRequests
                )
            )
            if let engines = stats?.engines, !engines.isEmpty {
                enginesDisclosure(engines)
            }
        }
    }

    /// Session vs. all-time counters; switching re-polls immediately.
    private var scopePicker: some View {
        Picker("Stats scope", selection: Binding(
            get: { monitor.statsScope },
            set: { monitor.setStatsScope($0) }
        )) {
            ForEach(StatsScope.allCases) { scope in
                Text(scope.displayName).tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
    }

    private func enginesDisclosure(_ engines: [EngineInfo]) -> some View {
        DisclosureGroup("Engines") {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(engines) { engine in
                    HStack {
                        Text(engine.id)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 12)
                        Text(engine.versionLabel)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 4)
        }
        .font(.caption)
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
        .frame(width: 320)
        .preferredColorScheme(.dark)
}
#endif

private extension EngineInfo {
    /// "v0.30.2 · abc1234" style label; either part may be missing.
    var versionLabel: String {
        var parts: [String] = []
        if let version { parts.append("v\(version)") }
        if let commit, !commit.isEmpty { parts.append(String(commit.prefix(7))) }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }
}