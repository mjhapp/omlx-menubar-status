import Foundation
import Testing

@testable import OMLXMenubarStatus

struct ServerAPIKeyMigrationTests {
    @Test("The legacy key copies into the server entry and the legacy is retired")
    func migratesLegacyKey() throws {
        let legacy = MockAPIKeyStore()
        try legacy.save("sk-legacy")
        let factory = MockServerAPIKeyStoreFactory()

        try LegacyAPIKeyMigration.migrate(
            into: "server-1", legacy: legacy, perServer: factory
        )

        let perServer = try #require(factory.keyStoreIfExists(for: "server-1"))
        #expect(try perServer.currentKey() == "sk-legacy")
        // The legacy entry is deleted, so the migration can never run twice.
        #expect(try legacy.currentKey() == nil)
    }

    @Test("No legacy key is a silent no-op")
    func withoutLegacyKey() throws {
        let legacy = MockAPIKeyStore()
        let factory = MockServerAPIKeyStoreFactory()

        try LegacyAPIKeyMigration.migrate(
            into: "server-1", legacy: legacy, perServer: factory
        )

        #expect(factory.keyStoreIfExists(for: "server-1") == nil)
    }

    @Test("A second migration run does nothing")
    func migrationIsIdempotent() throws {
        let legacy = MockAPIKeyStore()
        try legacy.save("sk-legacy")
        let factory = MockServerAPIKeyStoreFactory()

        try LegacyAPIKeyMigration.migrate(
            into: "server-1", legacy: legacy, perServer: factory
        )
        try LegacyAPIKeyMigration.migrate(
            into: "server-1", legacy: legacy, perServer: factory
        )

        let perServer = try #require(factory.keyStoreIfExists(for: "server-1"))
        #expect(try perServer.currentKey() == "sk-legacy")
    }

    @Test("An existing per-server key wins over the legacy copy")
    func perServerKeyWins() throws {
        let legacy = MockAPIKeyStore()
        try legacy.save("sk-legacy")
        let factory = MockServerAPIKeyStoreFactory()

        // Pre-seed the per-server entry through the factory.
        let seeded = try #require(factory.keyStore(for: "server-1"))
        try seeded.save("sk-newer")

        try LegacyAPIKeyMigration.migrate(
            into: "server-1", legacy: legacy, perServer: factory
        )

        #expect(try seeded.currentKey() == "sk-newer")
        #expect(try legacy.currentKey() == nil)
    }
}