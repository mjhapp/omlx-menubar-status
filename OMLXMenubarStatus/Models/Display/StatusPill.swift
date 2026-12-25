import Foundation

/// Header status pill for the dashboard: one short label describing the
/// server's current state, carrying the live rate while generating.
///
/// Pure value type so the derivation is unit-tested without SwiftUI.
struct StatusPill: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case idle
        /// A model is prefilling or generating; the summed live rate when
        /// the server reports one.
        case generating(rate: Double?)
        case waiting(count: Int)
        case offline
        case unauthorized
        case notConfigured
    }

    var kind: Kind

    /// Short label for the pill. Generating includes the live rate.
    var label: String {
        switch kind {
        case .idle:
            "Idle"
        case .generating(let rate):
            rate.map { "Generating · \(StatusFormat.tokensPerSecond($0)) tok/s" }
                ?? "Generating"
        case .waiting(let count):
            "Waiting · \(count)"
        case .offline:
            "Offline"
        case .unauthorized:
            "Check API key"
        case .notConfigured:
            "Not set up"
        }
    }

    static func make(
        phase: ConnectionPhase,
        snapshot: ServerSnapshot?
    ) -> StatusPill {
        switch phase {
        case .notConfigured:
            StatusPill(kind: .notConfigured)
        case .offline:
            StatusPill(kind: .offline)
        case .unauthorized:
            StatusPill(kind: .unauthorized)
        case .online:
            online(snapshot)
        }
    }

    private static func online(_ snapshot: ServerSnapshot?) -> StatusPill {
        guard let snapshot else { return StatusPill(kind: .idle) }
        let models = snapshot.activity?.models ?? []
        let working = models.contains {
            $0.phase == .prefilling || $0.phase == .generating
        }
        if working {
            return StatusPill(kind: .generating(rate: snapshot.activity?.liveGenerationRate))
        }
        let waiting = models.reduce(0) { $0 + $1.waitingRequests }
        if waiting > 0 {
            return StatusPill(kind: .waiting(count: waiting))
        }
        return StatusPill(kind: .idle)
    }
}