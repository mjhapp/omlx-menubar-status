import SwiftUI

/// Model-memory usage with the server's soft/hard pressure thresholds
/// marked on the bar.
struct MemoryCard: View {
    let memory: MemoryUsage
    let metrics: MemoryBarMetrics

    var body: some View {
        MetricCard(
            title: "Model Memory",
            badge: badge,
            badgeTint: MemoryPressureTint.numberTint(memory.pressureLevel),
            badgeStyle: .plain
        ) {
            VStack(alignment: .leading, spacing: DashboardTheme.spaceXXS + 2) {
                if let usage {
                    CardFigurePair(
                        value: StatusFormat.bytes(usage.used),
                        caption: "of \(StatusFormat.bytes(usage.total))",
                        tint: MemoryPressureTint.numberTint(
                            memory.pressureLevel
                        )
                    )
                    TrackBar(
                        fraction: usage.fraction,
                        tint: MemoryPressureTint.barTint(memory.pressureLevel),
                        softFraction: metrics.softFraction,
                        hardFraction: metrics.hardFraction
                    )
                    .accessibilityLabel("Model memory used")
                    Spacer(minLength: 0)
                    Divider()
                } else if let pressure = memory.pressureLevel {
                    Text(pressure)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let soft = memory.softBytes {
                    CardMetricRow(label: "Soft limit", value: StatusFormat.bytes(soft))
                }
                if let hard = memory.hardBytes {
                    CardMetricRow(label: "Hard limit", value: StatusFormat.bytes(hard))
                }
            }
        }
    }

    private var usage: (used: Int, total: Int, fraction: Double)? {
        guard let used = memory.usedBytes,
              let total = memory.maxBytes,
              total > 0
        else { return nil }
        return (used, total, min(1, Double(used) / Double(total)))
    }

    private var badge: String? {
        guard let usage else { return memory.pressureLevel }
        return StatusFormat.percent(
            Double(usage.used) / Double(usage.total) * 100
        )
    }
}

#if DEBUG
#Preview("Memory card — pressure ladder") {
    let makeMemory = { (level: String) in
        MemoryUsage(
            usedBytes: 49_000_000_000,
            maxBytes: 51_570_000_000,
            pressureLevel: level,
            softBytes: 46_400_000_000,
            hardBytes: 48_990_000_000
        )
    }
    return VStack(spacing: DashboardTheme.spaceXS) {
        MemoryCard(
            memory: makeMemory("ok"),
            metrics: MemoryBarMetrics(memory: makeMemory("ok"))
        )
        MemoryCard(
            memory: makeMemory("warn"),
            metrics: MemoryBarMetrics(memory: makeMemory("warn"))
        )
        MemoryCard(
            memory: makeMemory("hard"),
            metrics: MemoryBarMetrics(memory: makeMemory("hard"))
        )
    }
    .padding()
    .frame(width: 456)
    .preferredColorScheme(.light)
}
#endif