import Foundation
import Testing

@testable import OMLXMenubarStatus

struct KeychainAPIKeyStoreTests {
    private func makeStore() -> KeychainAPIKeyStore {
        KeychainAPIKeyStore(service: "OMLXMenubarStatusTests.\(UUID().uuidString)")
    }

    @Test("Keys round-trip through the Keychain, including overwrite")
    func keyRoundTrip() throws {
        let store = makeStore()
        defer { try? store.delete() }

        #expect(try store.currentKey() == nil)

        try store.save("sk-test-one")
        #expect(try store.currentKey() == "sk-test-one")

        try store.save("sk-test-two")
        #expect(try store.currentKey() == "sk-test-two")

        try store.delete()
        #expect(try store.currentKey() == nil)
    }

    @Test("Deleting a missing key is not an error")
    func deleteMissingKey() throws {
        let store = makeStore()
        try store.delete()
    }
}