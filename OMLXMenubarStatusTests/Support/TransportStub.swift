import Foundation

/// Records requests handed to an injected transport.
///
/// Lock-protected so it can cross the `@Sendable` closure boundary;
/// `@unchecked Sendable` is sound because every access goes through `lock`.
final class RequestRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [URLRequest] = []

    var requests: [URLRequest] {
        lock.withLock { recorded }
    }

    func record(_ request: URLRequest) {
        lock.withLock { recorded.append(request) }
    }
}

/// Builds the happy-path `(Data, URLResponse)` pair for a stubbed transport.
enum TransportStub {
    static func respond(_ request: URLRequest, status: Int, data: Data) throws -> (Data, URLResponse) {
        guard let url = request.url else {
            throw URLError(.badURL)
        }
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        ) else {
            throw URLError(.badServerResponse)
        }
        return (data, response)
    }
}
