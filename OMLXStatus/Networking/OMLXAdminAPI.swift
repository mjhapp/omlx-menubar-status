import Foundation

/// Read-only access to the oMLX admin endpoints this app polls.
protocol OMLXAdminAPI: Sendable {
    /// `GET /admin/api/stats?scope=session` — serving statistics.
    func fetchStats() async throws -> ServerStatsDTO
    /// `GET /admin/api/activity` — loaded models and live activity.
    func fetchActivity() async throws -> ServerActivityDTO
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
