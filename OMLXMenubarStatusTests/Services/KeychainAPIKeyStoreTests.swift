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