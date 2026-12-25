import Foundation

/// One server as shown by the fleet grid: a status dot, a name, and the
/// live generation rate while it generates.
struct ServerFleetEntry: Equatable, Sendable, Identifiable {
    var id: String
    var displayName: String
    var liveGenerationRate: Double?
    var isReachable: Bool
}

/// Builds the fleet display list. Phase 1 always produces at most one entry
/// from the single configured endpoint; Phase 2 fans out to every configured
/// server without changing these shapes.
enum ServerFleet {
    static func entries(
        endpointURL: URL?,
        phase: ConnectionPhase,
        liveGenerationRate: Double?
    ) -> [ServerFleetEntry] {
        guard endpointURL != nil else { return [] }
        let identity = ServerIdentity(url: endpointURL)
        return [
            ServerFleetEntry(
                id: identity.id,
                displayName: identity.displayName,
                liveGenerationRate: phase == .online ? liveGenerationRate : nil,
                isReachable: phase == .online
            ),
        ]
    }
}