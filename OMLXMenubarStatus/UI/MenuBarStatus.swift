import SwiftUI

/// Everything the menubar label and status header need, derived from the
/// monitor's state. Computed outside the views so the views stay dumb.
struct MenuBarStatus: Equatable {
    enum Tone: Equatable {
        case neutral
        case active
        case warning
        case critical
    }

    var systemImage: String
    var title: String?
    var tone: Tone

    var toneColor: Color {
        switch tone {
        case .neutral: .secondary
        case .active: .green
        case .warning: .orange
        case .critical: .red
        }
    }

    static func make(
        phase: ConnectionPhase,
        snapshot: ServerSnapshot?
    ) -> MenuBarStatus {
        switch phase {
        case .notConfigured:
            MenuBarStatus(systemImage: "bolt.slash", title: "OMLX", tone: .neutral)
        case .offline:
            MenuBarStatus(
                systemImage: "exclamationmark.triangle.fill",
                title: "Offline",
                tone: .warning
            )
        case .unauthorized:
            MenuBarStatus(
                systemImage: "key.horizontal.fill",
                title: "Auth failed",
                tone: .critical
            )
        case .online:
            onlineStatus(snapshot)
        }
    }

    /// While online, surface the live metric with the most urgency:
    /// prefill speed, then generation speed, then the queue, then idle.
    private static func onlineStatus(_ snapshot: ServerSnapshot?) -> MenuBarStatus {
        guard let snapshot else {
            return MenuBarStatus(systemImage: "bolt.fill", title: nil, tone: .active)
        }
        let models = snapshot.activity?.models ?? []

        if let prefill = models.first(where: { $0.phase == .prefilling }),
           let tokensPerSecond = prefill.prefill?.tokensPerSecond
        {
            return MenuBarStatus(
                systemImage: "bolt.horizontal.fill",
                title: "PRE \(StatusFormat.tokensPerSecond(tokensPerSecond)) tok/s",
                tone: .active
            )
        }

        if let generation = models.first(where: { $0.phase == .generating }),
           let tokensPerSecond = generation.generation?.tokensPerSecond
        {
            return MenuBarStatus(
                systemImage: "bolt.fill",
                title: "GEN \(StatusFormat.tokensPerSecond(tokensPerSecond)) tok/s",
                tone: .active
            )
        }

        let waiting = models.reduce(0) { $0 + $1.waitingRequests }
        if waiting > 0 {
            return MenuBarStatus(
                systemImage: "hourglass",
                title: "Q \(waiting)",
                tone: .warning
            )
        }

        return MenuBarStatus(systemImage: "bolt.fill", title: nil, tone: .active)
    }
}