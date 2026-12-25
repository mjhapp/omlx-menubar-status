import SwiftUI

/// One loaded model and what it is doing right now.
struct ModelActivityRow: View {
    let model: ModelActivity

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: model.phaseDisplay.symbol)
                    .foregroundStyle(model.phaseDisplay.tint)
                    .accessibilityHidden(true)
                Text(model.id)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if model.isPinned {
                    Image(systemName: "pin.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Pinned")
                }
                Spacer(minLength: 8)
                Text(model.phaseDisplay.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            detail
        }
        .padding(8)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var detail: some View {
        if model.isLoading {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Loading model…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            switch model.phase {
            case .prefilling:
                if let prefill = model.prefill {
                    prefillDetail(prefill)
                }
            case .generating:
                if let generation = model.generation {
                    Text(
                        "\(StatusFormat.tokens(generation.generatedTokens ?? 0)) tokens"
                            + rateSuffix(generation.tokensPerSecond)
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
                Text("Waiting × \(model.waitingRequests)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .idle:
                if let idle = model.idleSeconds {
                    Text("Idle \(StatusFormat.duration(idle))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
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
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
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
        ModelActivityRow(model: PreviewSamples.idleModel)
    }
    .padding(12)
    .frame(width: 320)
    .preferredColorScheme(.dark)
}
#endif