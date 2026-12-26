import Foundation

/// One configured oMLX server.
///
/// The identity is the `id`, never the URL: the same server may be
/// configured more than once, and each entry gets its own identifier and
/// Keychain account. `customName` overrides the URL-host display name
/// when set.
struct ServerConfig: Equatable, Sendable, Codable, Identifiable {
    var id: String
    var endpointURL: URL
    var customName: String?

    init(
        id: String = UUID().uuidString,
        endpointURL: URL,
        customName: String? = nil
    ) {
        self.id = id
        self.endpointURL = endpointURL
        self.customName = customName
    }

    /// Name shown in pickers and fleet cards: the custom name when set,
    /// otherwise the URL-host derivation.
    var displayName: String {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty { return trimmed }
        return ServerIdentity(url: endpointURL).displayName
    }
}
