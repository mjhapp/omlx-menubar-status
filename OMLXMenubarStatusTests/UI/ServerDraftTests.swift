import Foundation
import Testing

@testable import OMLXMenubarStatus

struct ServerDraftTests {
    private func draft(_ endpoint: String) -> ServerDraft {
        ServerDraft(
            id: "sample",
            endpointInput: endpoint,
            customNameInput: "",
            hasStoredAPIKey: false,
            isNew: false
        )
    }

    @Test(
        "Non-loopback HTTP endpoints are flagged",
        arguments: [
            "http://192.168.1.20:8000",
            "http://xcalibur:8000",
            "http://mac-mini-01.local:8000",
            "  http://192.168.1.20:8000/admin/  ",
            "HTTP://192.168.1.20:8000",
        ]
    )
    func flagsCleartextNetworkEndpoints(_ input: String) {
        #expect(draft(input).isInsecureEndpoint)
    }

    @Test(
        "Loopback HTTP endpoints are safe and not flagged",
        arguments: [
            "http://localhost:8000",
            "http://127.0.0.1:8000",
            "http://[::1]:8000",
        ]
    )
    func ignoresLoopback(_ input: String) {
        #expect(!draft(input).isInsecureEndpoint)
    }

    @Test("HTTPS endpoints are never flagged", arguments: [
        "https://xcalibur:8443",
        "https://192.168.1.20:8443",
    ])
    func ignoresHTTPS(_ input: String) {
        #expect(!draft(input).isInsecureEndpoint)
    }

    @Test(
        "Partial, unparsable, or non-HTTP input is not flagged",
        arguments: ["", "   ", "not a url", "http://", "192.168.1.20:8000", "ftp://192.168.1.20:8000"]
    )
    func ignoresUnparsableInput(_ input: String) {
        #expect(!draft(input).isInsecureEndpoint)
    }
}