import Foundation

/// Statistics window passed to `GET /admin/api/stats`.
enum StatsScope: String, CaseIterable, Sendable, Identifiable {
    /// Counters for the current server session.
    case session
    /// Counters persisted across server restarts.
    case alltime

    var id: String { rawValue }

    /// Label for the picker in the status window.
    var displayName: String {
        switch self {
        case .session: "Session"
        case .alltime: "All-time"
        }
    }
}

/// Read-only access to the oMLX admin endpoints this app polls.
protocol OMLXAdminAPI: Sendable {
    /// `GET /admin/api/stats?scope=…` — serving statistics.
    func fetchStats(scope: StatsScope) async throws -> ServerStatsDTO
    /// `GET /admin/api/activity` — loaded models and live activity.
    func fetchActivity() async throws -> ServerActivityDTO
    /// `GET /admin/api/device-info` — static hardware description.
    func fetchDeviceInfo() async throws -> DeviceInfoDTO
}

/// Failure modes the status monitor reacts to.
///
/// Descriptions must never contain the API key or response payloads: some
/// oMLX versions echo the key inside `/admin/api/stats` bodies.
enum OMLXAdminError: Error, Equatable, Sendable {
    /// The configured URL could not be turned into a request URL.
    case invalidURL(String)
    /// The server rejected the credentials (401/403), or none were sent.
    case unauthorized
    /// The server answered with an unexpected status code.
    case server(statusCode: Int)
    /// The request never completed: host unreachable, timeout, TLS, etc.
    case transport(String)
    /// The response was not a valid HTTP response.
    case invalidResponse
    /// The body did not decode into the expected shape.
    case decoding(String)
}

extension OMLXAdminError {
    /// Short, user-facing description for the status view.
    ///
    /// Never includes associated values from transport or decoding failures:
    /// response bodies can carry the server's API key in plain text.
    var statusMessage: String {
        switch self {
        case .invalidURL:
            "The server URL is not valid."
        case .unauthorized:
            "The server rejected the API key."
        case .server(let statusCode):
            "The server returned HTTP \(statusCode)."
        case .transport:
            "Can't reach the server."
        case .invalidResponse:
            "The server sent an unexpected response."
        case .decoding:
            "The server sent data this app can't read."
        }
    }
}
