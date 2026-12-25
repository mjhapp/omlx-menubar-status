import SwiftUI

/// Everything the menubar label needs, derived from the monitor's state.
/// Computed outside the views so the views stay dumb.
///
/// The menubar item is icon-only — no text or numbers. `MenuBarExtra`
/// renders the label as a monochrome template, so the state cue is the
/// glyph shape (hollow vs. filled bolt); the tone color still applies to
/// the icon inside the pull-down, where SwiftUI honors it.
struct MenuBarStatus: Equatable {
    enum Tone: Equatable {
        /// Follows the menubar appearance: black in light, white in dark.
        case primary
        /// Green while a model is prefilling or generating.
        case active
        /// Orange for unreachable servers and backed-up queues.
        case warning
        /// Red for auth failures.
        case critical
        /// Dimmed for "not configured".
        case neutral
    }

    var systemImage: String
    var tone: Tone

    var toneColor: Color {
        switch tone {
        case .primary: .primary
        case .active: .green
        case .warning: .orange
        case .critical: .red
        case .neutral: .secondary
        }
    }

    static func make(
        phase: ConnectionPhase,
        snapshot: ServerSnapshot?
    ) -> MenuBarStatus {
        switch phase {
        case .notConfigured:
            MenuBarStatus(systemImage: "bolt.slash", tone: .neutral)
        case .offline:
            MenuBarStatus(
                systemImage: "exclamationmark.triangle.fill",
                tone: .warning
            )
        case .unauthorized:
            MenuBarStatus(
                systemImage: "key.horizontal.fill",
                tone: .critical
            )
        case .online:
            onlineStatus(snapshot)
        }
    }

    /// The menubar renders the label as a monochrome template, so the state
    /// cue is the glyph shape: hollow `bolt` while idle, filled `bolt.fill`
    /// while a model has real work in flight, an hourglass while queued.
    private static func onlineStatus(_ snapshot: ServerSnapshot?) -> MenuBarStatus {
        guard let snapshot else {
            return MenuBarStatus(systemImage: "bolt", tone: .primary)
        }
        let models = snapshot.activity?.models ?? []

        let working = models.contains {
            $0.phase == .prefilling || $0.phase == .generating
        }
        if working {
            return MenuBarStatus(systemImage: "bolt.fill", tone: .active)
        }

        let waiting = models.reduce(0) { $0 + $1.waitingRequests }
        if waiting > 0 {
            return MenuBarStatus(systemImage: "hourglass", tone: .primary)
        }

        return MenuBarStatus(systemImage: "bolt", tone: .primary)
    }
}