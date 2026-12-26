import SwiftUI

/// Severity of the server-reported memory pressure, decoupled from the
/// concrete colors so the mapping stays unit-testable.
enum MemoryPressureState: Equatable, Sendable {
    /// Healthy — the server reports "ok", nothing, or an unknown level.
    case healthy
    /// The server warns of rising pressure.
    case warning
    /// The server reports hard or critical pressure.
    case critical
}

/// Memory color mapping shared by every screen that shows memory.
///
/// Numbers: rust at critical/hard, orange at warning, black otherwise.
/// The usage bar follows the same ladder but uses blue for healthy.
/// The menubar label is intentionally not covered — it stays black.
enum MemoryPressureTint {
    static func state(_ level: String?) -> MemoryPressureState {
        switch level {
        case "critical", "hard": .critical
        case "soft", "warn", "warning": .warning
        default: .healthy
        }
    }

    /// Tint for a memory number.
    static func numberTint(_ level: String?) -> Color {
        tint(state(level), healthy: .primary)
    }

    /// Tint for the memory usage bar: the number ladder with blue
    /// instead of black at healthy.
    static func barTint(_ level: String?) -> Color {
        tint(state(level), healthy: .blue)
    }

    private static func tint(
        _ state: MemoryPressureState,
        healthy: Color
    ) -> Color {
        switch state {
        case .critical: DashboardTheme.memoryAccent
        case .warning: .orange
        case .healthy: healthy
        }
    }
}