import Foundation
import Security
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

    @Test("Saving writes the label on add and relabels on update")
    func labelIsWrittenAndUpdated() throws {
        let service = "OMLXMenubarStatusTests.\(UUID().uuidString)"
        let account = "server-a"
        // Sequential test, but the provider is @Sendable, so the mutable
        // label lives in a box rather than a captured var.
        final class LabelBox: @unchecked Sendable {
            var label: String
            init(_ label: String) { self.label = label }
        }
        let labelBox = LabelBox("OMLX API key — Lab box")
        let store = KeychainAPIKeyStore(
            service: service,
            account: account,
            labelProvider: { _ in labelBox.label }
        )
        defer { try? store.delete() }

        try store.save("sk-test-one")
        #expect(try Self.readLabel(service: service, account: account) == "OMLX API key — Lab box")

        // Re-saving under a new name relabels the existing item.
        labelBox.label = "OMLX API key — Studio"
        try store.save("sk-test-two")
        #expect(try Self.readLabel(service: service, account: account) == "OMLX API key — Studio")
    }

    @Test("A nil label provider never writes a provider-style label")
    func unlabeledWithoutProvider() throws {
        let service = "OMLXMenubarStatusTests.\(UUID().uuidString)"
        let account = "server-a"
        let store = KeychainAPIKeyStore(service: service, account: account)
        defer { try? store.delete() }

        try store.save("sk-test-one")
        // Without a provider the store writes no label of its own; the
        // system defaults the attribute to the service name.
        let label = try Self.readLabel(service: service, account: account)
        #expect(label?.contains("OMLX API key") != true)
    }

    /// Reads the item's `kSecAttrLabel` with the same service/account
    /// lookup the store performs; nil when the item has no label.
    private static func readLabel(service: String, account: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnAttributes as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return (result as? [String: Any])?[kSecAttrLabel as String] as? String
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }
}

struct KeychainLabelFormattingTests {
    @Test("A named server formats the consent-dialog label")
    func namedServer() {
        #expect(omlxKeychainLabel(forServerNamed: "Lab box") == "OMLX API key — Lab box")
    }

    @Test("Unknown or unnamed servers get no label")
    func unnamedServer() {
        #expect(omlxKeychainLabel(forServerNamed: nil) == nil)
        #expect(omlxKeychainLabel(forServerNamed: "") == nil)
    }
}

struct CachingAPIKeyStoreTests {
    /// Counting double so tests can assert how often the underlying
    /// store is consulted.
    private final class CountingStore: APIKeyStore, @unchecked Sendable {
        private let lock = NSLock()
        private var storage: String?
        private(set) var readCount = 0

        var reads: Int { lock.withLock { readCount } }

        func currentKey() throws -> String? {
            lock.withLock {
                readCount += 1
                return storage
            }
        }

        func save(_ key: String) throws {
            lock.withLock { storage = key }
        }

        func delete() throws {
            lock.withLock { storage = nil }
        }
    }

    @Test("Repeated reads hit the cache, not the wrapped store")
    func readsAreMemoized() throws {
        let wrapped = CountingStore()
        try wrapped.save("sk-one")
        let store = CachingAPIKeyStore(wrapping: wrapped)

        #expect(try store.currentKey() == "sk-one")
        #expect(try store.currentKey() == "sk-one")
        #expect(try store.currentKey() == "sk-one")
        #expect(wrapped.reads == 1)
    }

    @Test("A nil key is cached too")
    func nilKeyIsCached() throws {
        let wrapped = CountingStore()
        let store = CachingAPIKeyStore(wrapping: wrapped)

        #expect(try store.currentKey() == nil)
        #expect(try store.currentKey() == nil)
        #expect(wrapped.reads == 1)
    }

    @Test("Saving through the cache updates both layers")
    func saveInvalidatesCache() throws {
        let wrapped = CountingStore()
        let store = CachingAPIKeyStore(wrapping: wrapped)
        #expect(try store.currentKey() == nil)

        try store.save("sk-two")
        #expect(try store.currentKey() == "sk-two")
        #expect(try wrapped.currentKey() == "sk-two")
    }

    @Test("Deleting through the cache clears it")
    func deleteInvalidatesCache() throws {
        let wrapped = CountingStore()
        try wrapped.save("sk-three")
        let store = CachingAPIKeyStore(wrapping: wrapped)
        #expect(try store.currentKey() == "sk-three")

        try store.delete()
        #expect(try store.currentKey() == nil)
    }
}

struct KeychainServerAPIKeyStoreFactoryTests {
    @Test("The factory hands out one shared store per server ID")
    func sharesStoresPerServer() {
        let factory = KeychainServerAPIKeyStoreFactory(
            service: "OMLXMenubarStatusTests.\(UUID().uuidString)"
        )
        let first = factory.keyStore(for: "server-a")
        let again = factory.keyStore(for: "server-a")
        let other = factory.keyStore(for: "server-b")

        #expect(first as AnyObject === again as AnyObject)
        #expect(first as AnyObject !== other as AnyObject)
    }
}