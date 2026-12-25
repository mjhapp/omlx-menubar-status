import Foundation
import Testing

@testable import OMLXMenubarStatus

struct OMLXHTTPClientTests {
    private let baseURLString = "http://192.168.1.20:8000"

    private func makeClient(
        url: URL,
        apiKey: String? = "test-key",
        status: Int = 200,
        body: String = "{}",
        recorder: RequestRecorder = RequestRecorder()
    ) -> (OMLXHTTPClient, RequestRecorder) {
        let data = Data(body.utf8)
        let client = OMLXHTTPClient(baseURL: url, apiKey: apiKey) { request in
            recorder.record(request)
            return try TransportStub.respond(request, status: status, data: data)
        }
        return (client, recorder)
    }

    private func requireBaseURL() throws -> URL {
        try #require(URL(string: baseURLString))
    }

    @Test("fetchStats requests session stats with Bearer auth and decodes")
    func fetchStats() async throws {
        let base = try requireBaseURL()
        let (client, recorder) = makeClient(url: base, body: Fixtures.statsFull)
        let stats = try await client.fetchStats(scope: .session)
        #expect(stats.totalRequests == 1523)

        let request = try #require(recorder.requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.absoluteString == "http://192.168.1.20:8000/admin/api/stats?scope=session")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test("fetchStats honors the requested scope")
    func fetchStatsAlltimeScope() async throws {
        let base = try requireBaseURL()
        let (client, recorder) = makeClient(url: base, body: Fixtures.statsMinimal)
        _ = try await client.fetchStats(scope: .alltime)
        let request = try #require(recorder.requests.first)
        #expect(request.url?.absoluteString == "http://192.168.1.20:8000/admin/api/stats?scope=alltime")
    }

    @Test("fetchActivity requests activity and decodes")
    func fetchActivity() async throws {
        let base = try requireBaseURL()
        let (client, recorder) = makeClient(url: base, body: Fixtures.activityBusy)
        let activity = try await client.fetchActivity()
        #expect(activity.activeModels?.models?.count == 2)

        let request = try #require(recorder.requests.first)
        #expect(request.url?.absoluteString == "http://192.168.1.20:8000/admin/api/activity")
    }

    @Test("fetchDeviceInfo requests the device endpoint and decodes")
    func fetchDeviceInfo() async throws {
        let base = try requireBaseURL()
        let (client, recorder) = makeClient(url: base, body: Fixtures.deviceInfoFull)
        let info = try await client.fetchDeviceInfo()
        #expect(info.chipName == "M5")
        #expect(info.memoryGb == 64)
        #expect(info.gpuCores == 40)

        let request = try #require(recorder.requests.first)
        #expect(request.url?.absoluteString == "http://192.168.1.20:8000/admin/api/device-info")
    }

    @Test("A stray path or trailing slash in the base URL is normalized away")
    func normalizesBaseURL() async throws {
        let messy = try #require(URL(string: "http://192.168.1.20:8000/admin/some/page/"))
        let (client, recorder) = makeClient(url: messy, body: Fixtures.statsMinimal)
        _ = try await client.fetchStats(scope: .session)
        let request = try #require(recorder.requests.first)
        #expect(request.url?.absoluteString == "http://192.168.1.20:8000/admin/api/stats?scope=session")
    }

    @Test("A missing base URL host is rejected before any request")
    func rejectsHostlessBaseURL() async throws {
        let client = OMLXHTTPClient(baseURL: try #require(URL(string: "/relative/path")), apiKey: nil) { _ in
            throw URLError(.badURL)
        }
        do {
            _ = try await client.fetchStats(scope: .session)
            Issue.record("Expected fetchStats to throw for a hostless URL")
        } catch let error as OMLXAdminError {
            #expect(error == .invalidURL("/relative/path"))
        }
    }

    @Test(arguments: [401, 403])
    func authFailuresMapToUnauthorized(status: Int) async throws {
        let base = try requireBaseURL()
        let (client, _) = makeClient(url: base, status: status, body: #"{"detail":"Admin authentication required"}"#)
        do {
            _ = try await client.fetchStats(scope: .session)
            Issue.record("Expected fetchStats to throw for status \(status)")
        } catch let error as OMLXAdminError {
            #expect(error == .unauthorized)
        }
    }

    @Test("Other error statuses map to server(statusCode:)")
    func serverErrorStatuses() async throws {
        let base = try requireBaseURL()
        let (client, _) = makeClient(url: base, status: 503, body: "{}")
        do {
            _ = try await client.fetchActivity()
            Issue.record("Expected fetchActivity to throw for status 503")
        } catch let error as OMLXAdminError {
            #expect(error == .server(statusCode: 503))
        }
    }

    @Test("Transport failures map to transport")
    func transportFailure() async throws {
        let base = try requireBaseURL()
        let client = OMLXHTTPClient(baseURL: base, apiKey: "test-key") { _ in
            throw URLError(.cannotConnectToHost)
        }
        do {
            _ = try await client.fetchStats(scope: .session)
            Issue.record("Expected fetchStats to throw on a transport failure")
        } catch let error as OMLXAdminError {
            guard case .transport = error else {
                Issue.record("Expected .transport, got \(error)")
                return
            }
        }
    }

    @Test("Undecodable bodies map to decoding without leaking the payload")
    func decodingFailureDoesNotLeakPayload() async throws {
        let base = try requireBaseURL()
        // Wrong type for total_requests plus an echoed secret in the body.
        let body = #"{"total_requests": {"nested": true}, "api_key": "sk-secret-echo"}"#
        let (client, _) = makeClient(url: base, body: body)
        do {
            _ = try await client.fetchStats(scope: .session)
            Issue.record("Expected fetchStats to throw on an undecodable body")
        } catch let error as OMLXAdminError {
            guard case let .decoding(description) = error else {
                Issue.record("Expected .decoding, got \(error)")
                return
            }
            #expect(!description.contains("sk-secret-echo"))
        }
    }

    @Test(arguments: [nil, ""])
    func noKeySendsNoAuthorizationHeader(apiKey: String?) async throws {
        let base = try requireBaseURL()
        let (client, recorder) = makeClient(url: base, apiKey: apiKey, body: Fixtures.statsMinimal)
        _ = try await client.fetchStats(scope: .session)
        let request = try #require(recorder.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test("The default session is ephemeral with a request timeout")
    func defaultSessionConfiguration() {
        let session = OMLXHTTPClient.makeSession(timeout: 3)
        #expect(session.configuration.timeoutIntervalForRequest == 3)
        #expect(session.configuration.urlCache == nil)
    }
}
