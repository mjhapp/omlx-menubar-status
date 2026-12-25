import SwiftUI

/// One loaded model and what it is doing right now.
struct ModelActivityRow: View {
    let model: ModelActivity

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
            HStack(spacing: 6) {
                Image(systemName: model.phaseDisplay.symbol)
                    .foregroundStyle(model.phaseDisplay.tint)
                    .accessibilityHidden(true)
                Text(model.id)
                    .fontWeight(.medium)
                    .fontDesign(.monospaced)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                if let size = model.sizeLabel {
                    Text(size)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Model size \(size)")
                }
                if model.isPinned {
                    Image(systemName: "pin.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Pinned")
                }
                phasePill
            }
            detail
        }
        .padding(DashboardTheme.spaceXS)
        .background(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                .fill(.quaternary.opacity(0.25))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    /// Trailing capsule naming the current phase; the icon carries the tone.
    private var phasePill: some View {
        Text(model.phaseDisplay.text)
            .font(.caption2.weight(.medium))
            .foregroundStyle(model.phaseDisplay.tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(model.phaseDisplay.tint.opacity(0.15), in: Capsule())
    }

    @ViewBuilder
    private var detail: some View {
        if model.isLoading {
            loadingDetail
        } else {
            switch model.phase {
            case .prefilling:
                if let prefill = model.prefill {
                    prefillDetail(prefill)
                }
            case .generating:
                if let generation = model.generation {
                    // Token count on the leading edge, instantaneous rate at
                    // the card's bottom-right corner.
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(generatingText(generation))
                            .font(.caption)
                            .foregroundStyle(generation.isStalled ? .orange : .secondary)
                        Spacer(minLength: 8)
                        if let rate = generation.tokensPerSecond {
                            Text("\(StatusFormat.tokensPerSecond(rate)) tok/s")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            case .running:
                if let activity = model.engineActivities.first {
                    Text([activity.kind, activity.detail]
                        .compactMap { $0 }
                        .joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            case .waiting:
                Text(waitingText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .idle:
                if let line = idleLine {
                    Text(line)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Load progress with the server's own estimate, falling back to an
    /// indeterminate spinner while no estimate exists yet.
    @ViewBuilder
    private var loadingDetail: some View {
        if let loading = model.loading,
           let elapsed = loading.elapsedSeconds,
           let estimated = loading.estimatedTotalSeconds,
           estimated > 0
        {
            let fraction = min(1, elapsed / estimated)
            let remaining = loading.remainingSeconds ?? max(0, estimated - elapsed)
            VStack(alignment: .leading, spacing: 2) {
                ProgressView(value: fraction)
                    .accessibilityLabel("Loading model progress")
                Text("Loading model… · ETA \(StatusFormat.duration(remaining))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Loading model…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Idle duration plus how long the model stays resident: pinned models
    /// never unload; others count down to eviction.
    private var idleLine: String? {
        var parts: [String] = []
        if let idle = model.idleSeconds {
            parts.append("Idle \(StatusFormat.duration(idle))")
        }
        if model.isPinned {
            parts.append("pinned — stays loaded")
        } else if let ttl = model.ttlRemainingSeconds {
            parts.append("unloads in \(StatusFormat.duration(ttl))")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func prefillDetail(_ prefill: PrefillProgress) -> some View {
        if let processed = prefill.processedTokens,
           let total = prefill.totalTokens,
           total > 0
        {
            VStack(alignment: .leading, spacing: 2) {
                ProgressView(value: min(1, Double(processed) / Double(total)))
                    .accessibilityLabel("Prefill progress")
                Text(
                    "\(StatusFormat.tokens(processed))/\(StatusFormat.tokens(total)) tokens"
                        + rateSuffix(prefill.tokensPerSecond)
                        + (prefill.etaSeconds.map { " · ETA \(StatusFormat.duration($0))" } ?? "")
                        + (prefill.detail.map { " · \($0)" } ?? "")
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    /// "512 tokens ×3" with a batch count when several requests generate at
    /// once and a stall warning when tokens stop flowing; the instantaneous
    /// rate is rendered separately at the row's trailing edge.
    private func generatingText(_ generation: GenerationProgress) -> String {
        var text = "\(StatusFormat.tokens(generation.generatedTokens ?? 0)) tokens"
        if model.generatingCount > 1 {
            text += " ×\(model.generatingCount)"
        }
        if generation.isStalled, let age = generation.lastActivityAgeSeconds {
            text += " · stalled \(StatusFormat.duration(age))"
        }
        return text
    }

    private var waitingText: String {
        var text = "Waiting × \(model.waitingRequests)"
        if let longest = model.longestWaitSeconds {
            text += " · longest \(StatusFormat.duration(longest))"
        }
        return text
    }

    private func rateSuffix(_ tokensPerSecond: Double?) -> String {
        guard let tokensPerSecond else { return "" }
        return " · \(StatusFormat.tokensPerSecond(tokensPerSecond)) tok/s"
    }
}

private extension ModelActivity {
    /// Icon, caption, and tint for the model's current phase.
    var phaseDisplay: (symbol: String, text: String, tint: Color) {
        switch phase {
        case .prefilling:
            ("bolt.horizontal.fill", "Prefilling", .orange)
        case .generating:
            ("bolt.fill", "Generating", .green)
        case .running:
            ("gearshape.fill", "Running", .blue)
        case .waiting:
            ("hourglass", "Waiting", .orange)
        case .idle:
            ("moon", "Idle", .secondary)
        }
    }
}

#if DEBUG
#Preview("Model rows") {
    VStack(spacing: 8) {
        ModelActivityRow(model: PreviewSamples.busyModel)
        ModelActivityRow(model: PreviewSamples.loadingModel)
        ModelActivityRow(model: PreviewSamples.idleModel)
        ModelActivityRow(model: PreviewSamples.pinnedModel)
    }
    .padding(12)
    .frame(width: 380)
    .preferredColorScheme(.dark)
}
#endif