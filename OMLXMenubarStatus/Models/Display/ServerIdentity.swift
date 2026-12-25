import Foundation

/// A configured server, described for picker menus and fleet cards.
///
/// Phase 1 builds a single identity from the configured endpoint; Phase 2
/// builds one per configured server.
struct ServerIdentity: Equatable, Sendable, Identifiable, Hashable {
    var id: String
    var displayName: String

    init(id: String? = nil, url: URL?) {
        self.id = id ?? url?.host ?? "default"
        displayName = Self.makeDisplayName(url: url)
    }

    private static func makeDisplayName(url: URL?) -> String {
        guard let host = url?.host, !host.isEmpty else { return "Server" }
        if isLoopback(host) { return "\(host) (local)" }
        return host
    }

    /// Loopback hosts get a " (local)" suffix in the display name.
    static func isLoopback(_ host: String) -> Bool {
        host == "localhost"
            || host == "::1"
            || host.hasPrefix("127.")
    }
}