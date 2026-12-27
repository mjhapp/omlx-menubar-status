import Foundation

/// One configured oMLX server.
///
/// The identity is the `id`, never the URL: the same server may be
/// configured more than once, and each entry gets its own identifier and
/// Keychain account. `customName` overrides the URL-host display name
/// when set. `showsInBars` decides whether the server appears in the top
/// and side bar placements; the dropdown and floating grid always show
/// every server.
struct ServerConfig: Equatable, Sendable, Codable, Identifiable {
    var id: String
    var endpointURL: URL
    var customName: String?
    /// Whether the server appears in the bar placements (`.top`,
    /// `.side`). Defaults to true; configs persisted before this
    /// existed decode as shown.
    var showsInBars: Bool

    init(
        id: String = UUID().uuidString,
        endpointURL: URL,
        customName: String? = nil,
        showsInBars: Bool = true
    ) {
        self.id = id
        self.endpointURL = endpointURL
        self.customName = customName
        self.showsInBars = showsInBars
    }

    private enum CodingKeys: String, CodingKey {
        case id, endpointURL, customName, showsInBars
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        endpointURL = try container.decode(URL.self, forKey: .endpointURL)
        customName = try container.decodeIfPresent(
            String.self,
            forKey: .customName
        )
        showsInBars = try container.decodeIfPresent(
            Bool.self,
            forKey: .showsInBars
        ) ?? true
    }

    /// Name shown in pickers and fleet cards: the custom name when set,
    /// otherwise the URL-host derivation.
    var displayName: String {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty { return trimmed }
        return ServerIdentity(url: endpointURL).displayName
    }
}
