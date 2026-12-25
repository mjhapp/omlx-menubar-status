import Foundation

/// URLSession-based `OMLXAdminAPI` that authenticates with the server's
/// main API key as a Bearer token.
///
/// The base URL is normalized to scheme + host + port, so a user-pasted
/// address with a stray path or trailing slash still reaches the admin
/// endpoints. An empty or missing key sends no `Authorization` header,
/// which supports servers running with authentication disabled.
struct OMLXHTTPClient: OMLXAdminAPI {
    private let baseURL: URL
    private let apiKey: String?
    /// Transport seam. The default wraps an ephemeral `URLSession`;
    /// tests inject a closure instead.
    private let send: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    init(baseURL: URL, apiKey: String?, session: URLSession = Self.makeSession()) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.send = { request in
            try await session.data(for: request)
        }
    }

    init(
        baseURL: URL,
        apiKey: String?,
        send: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.send = send
    }

    // MARK: - OMLXAdminAPI

    func fetchStats(scope: StatsScope) async throws -> ServerStatsDTO {
        let request = try makeRequest(
            path: "/admin/api/stats",
            query: [URLQueryItem(name: "scope", value: scope.rawValue)]
        )
        let (data, response) = try await perform(request)
        return try decode(ServerStatsDTO.self, data: data, response: response)
    }

    func fetchActivity() async throws -> ServerActivityDTO {
        let request = try makeRequest(path: "/admin/api/activity")
        let (data, response) = try await perform(request)
        return try decode(ServerActivityDTO.self, data: data, response: response)
    }

    func fetchDeviceInfo() async throws -> DeviceInfoDTO {
        let request = try makeRequest(path: "/admin/api/device-info")
        let (data, response) = try await perform(request)
        return try decode(DeviceInfoDTO.self, data: data, response: response)
    }

    // MARK: - Request plumbing

    private func perform(_ request: URLRequest) async throws -> (Data, URLResponse) {
        var request = request
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await send(request)
        } catch {
            throw OMLXAdminError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw OMLXAdminError.invalidResponse
        }
        switch http.statusCode {
        case 200..<300:
            return (data, response)
        case 401, 403:
            throw OMLXAdminError.unauthorized
        default:
            throw OMLXAdminError.server(statusCode: http.statusCode)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, data: Data, response: URLResponse) throws -> T {
        do {
            return try OMLXJSON.makeDecoder().decode(type, from: data)
        } catch {
            // localizedDescription is generic ("The data couldn't be read…");
            // never include the payload, which may contain the echoed key.
            throw OMLXAdminError.decoding(error.localizedDescription)
        }
    }

    private func makeRequest(path: String, query: [URLQueryItem] = []) throws -> URLRequest {
        var components = URLComponents()
        guard
            let scheme = baseURL.scheme,
            let host = baseURL.host,
            !host.isEmpty
        else {
            throw OMLXAdminError.invalidURL(baseURL.absoluteString)
        }
        components.scheme = scheme
        components.host = host
        components.port = baseURL.port
        components.path = path
        components.queryItems = query.isEmpty ? nil : query
        guard let url = components.url else {
            throw OMLXAdminError.invalidURL(baseURL.absoluteString)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return request
    }

    /// Ephemeral session: no cookies or on-disk cache. Authentication is a
    /// per-request Bearer header, so nothing needs to persist between polls.
    static func makeSession(timeout: TimeInterval = 5) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout * 2
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }
}
