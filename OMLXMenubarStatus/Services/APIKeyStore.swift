import Foundation
import Security

/// Storage for the oMLX server API key. The key lives in the Keychain,
/// never in UserDefaults, and is never logged or shown in error text.
protocol APIKeyStore: Sendable {
    func currentKey() throws -> String?
    func save(_ key: String) throws
    func delete() throws
}

/// Hands out one key store per configured server. Each server's Keychain
/// account is its server ID, so the same URL added twice gets two
/// independent key entries.
protocol ServerAPIKeyStoreFactory: Sendable {
    func keyStore(for serverID: String) -> any APIKeyStore
}

/// Human-readable Keychain label for a saved server key, e.g.
/// "OMLX API key — Lab box". The consent dialog shows this instead of
/// an empty name; nil falls back to an unlabeled item.
typealias KeychainLabelProvider = @Sendable (String) -> String?

/// Formats the per-server Keychain label; nil when the server is unknown
/// or unnamed.
func omlxKeychainLabel(forServerNamed name: String?) -> String? {
    guard let name, !name.isEmpty else { return nil }
    return "OMLX API key — \(name)"
}

/// Caches a server's key so one launch reads each Keychain entry once
/// instead of on every poll restart, settings open, and migration check.
/// The cache invalidates on save and delete so writes always win.
final class CachingAPIKeyStore: APIKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private let wrapped: any APIKeyStore
    private var cache: String??

    init(wrapping wrapped: any APIKeyStore) {
        self.wrapped = wrapped
    }

    func currentKey() throws -> String? {
        try lock.withLock {
            if let cache {
                return cache
            }
            let key = try wrapped.currentKey()
            cache = key
            return key
        }
    }

    func save(_ key: String) throws {
        try wrapped.save(key)
        lock.withLock { cache = key }
    }

    func delete() throws {
        try wrapped.delete()
        lock.withLock { cache = nil }
    }
}

/// Memoizes one wrapping store per server ID for the app's lifetime, so
/// repeated `keyStore(for:)` calls share a single cached reader instead
/// of re-hitting the Keychain.
final class KeychainServerAPIKeyStoreFactory: ServerAPIKeyStoreFactory, @unchecked Sendable {
    private let lock = NSLock()
    private let service: String
    private let labelProvider: KeychainLabelProvider?
    private var stores: [String: any APIKeyStore] = [:]

    init(
        service: String = "com.marshallhapp.OMLXMenubarStatus.apiKey",
        labelProvider: KeychainLabelProvider? = nil
    ) {
        self.service = service
        self.labelProvider = labelProvider
    }

    func keyStore(for serverID: String) -> any APIKeyStore {
        lock.withLock {
            if let existing = stores[serverID] {
                return existing
            }
            let store = CachingAPIKeyStore(
                wrapping: KeychainAPIKeyStore(
                    service: service,
                    account: serverID,
                    labelProvider: labelProvider
                )
            )
            stores[serverID] = store
            return store
        }
    }
}

/// Moves the legacy single-server key into a per-server entry.
///
/// Runs once: after the copy the legacy entry is deleted, so repeated
/// calls are no-ops. When the per-server entry already holds a key, the
/// copy is skipped — the per-server entry wins. No key material is ever
/// logged or surfaced in error text.
enum LegacyAPIKeyMigration {
    static func migrate(
        into serverID: String,
        legacy: any APIKeyStore,
        perServer: any ServerAPIKeyStoreFactory
    ) throws {
        guard let key = try legacy.currentKey() else { return }
        let store = perServer.keyStore(for: serverID)
        if try store.currentKey() == nil {
            try store.save(key)
        }
        try legacy.delete()
    }
}

struct KeychainAPIKeyStore: APIKeyStore {
    private let service: String
    private let account: String
    /// Resolves the item's human-readable label at save time; nil leaves
    /// the item unlabeled.
    private let labelProvider: KeychainLabelProvider?

    init(
        service: String = "com.marshallhapp.OMLXMenubarStatus.apiKey",
        account: String = "server",
        labelProvider: KeychainLabelProvider? = nil
    ) {
        self.service = service
        self.account = account
        self.labelProvider = labelProvider
    }

    func currentKey() throws -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = kCFBooleanTrue
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func save(_ key: String) throws {
        guard let data = key.data(using: .utf8) else {
            throw KeychainError.unexpectedStatus(errSecParam)
        }
        switch SecItemCopyMatching(baseQuery as CFDictionary, nil) {
        case errSecSuccess:
            let updateStatus = SecItemUpdate(
                baseQuery as CFDictionary,
                labelAttributes.merging([kSecValueData as String: data]) { _, new in new }
                    as CFDictionary
            )
            guard updateStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(updateStatus)
            }
        case errSecItemNotFound:
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery.merge(labelAttributes) { _, new in new }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(addStatus)
            }
        default:
            throw KeychainError.unexpectedStatus(SecItemCopyMatching(baseQuery as CFDictionary, nil))
        }
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    /// Label attributes applied on add and on update, so an item saved
    /// before labels existed gets labeled on the next save.
    private var labelAttributes: [String: Any] {
        guard let label = labelProvider?(account), !label.isEmpty else {
            return [:]
        }
        return [kSecAttrLabel as String: label]
    }
}

enum KeychainError: Error, Equatable, LocalizedError {
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case let .unexpectedStatus(status):
            // Contains no key material.
            "Keychain operation failed with OSStatus \(status)."
        }
    }
}
