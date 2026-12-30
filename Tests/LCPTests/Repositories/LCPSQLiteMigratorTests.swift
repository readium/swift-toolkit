//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
@testable import ReadiumAdapterLCPSQLite
@testable import ReadiumLCP
@testable import ReadiumShared
import SQLite3
import Testing

enum LCPSQLiteMigratorTests {
    struct Importing {
        private let fixture = Fixture()

        /// Databases created with the SQLite repositories of these versions of
        /// Readium, the first and last ones of 3.x.
        ///
        /// `hash-a` was added twice, first with `old-user` and `https://old`.
        @Test(arguments: ["3.0.0", "3.11.1"])
        func databaseFromReadium3(version: String) async throws {
            try fixture.copyDatabase(fromReadium: version)

            let result = try await fixture.migrate()

            #expect(result.isSuccess)
            #expect(result.licenses == counts(migrated: 3))
            #expect(result.passphrases == counts(migrated: 3))
            #expect(result.isDatabaseDeleted)

            let licenses = fixture.licenses
            #expect(try await licenses.rights(for: "limited") == [5, 60])
            #expect(try await licenses.rights(for: "consumed") == [0, 0])
            #expect(try await licenses.rights(for: "unlimited") == [nil, nil])
            #expect(try await licenses.isDeviceRegistered(for: "limited"))
            #expect(try await !licenses.isDeviceRegistered(for: "consumed"))
            #expect(try await licenses.isDeviceRegistered(for: "unlimited"))

            #expect(try fixture.storedPassphrases() == [
                StoredPassphrase(passphraseHash: "hash-a", provider: "https://new", userID: "new-user"),
                StoredPassphrase(passphraseHash: "hash-b", provider: "https://b", userID: nil),
                StoredPassphrase(passphraseHash: "hash-c", provider: nil, userID: "c"),
            ])
        }

        @Test func addingTheDocumentKeepsTheImportedRights() async throws {
            try fixture.copyDatabase(fromReadium: "3.11.1")
            _ = try await fixture.migrate()
            let licenses = fixture.licenses
            #expect(try await licenses.license(for: "limited") == nil)

            try await licenses.addLicense(licenseDocument(id: "limited", print: 10, copy: 100))

            #expect(try await licenses.license(for: "limited")?.id == "limited")
            #expect(try await licenses.rights(for: "limited") == [5, 60])
            #expect(try await licenses.isDeviceRegistered(for: "limited"))
        }

        @Test func customRepositories() async throws {
            try fixture.copyDatabase(fromReadium: "3.11.1")
            let licenses = InMemoryLCPLicenseRepository()
            _ = try await licenses.importLicenseRights(
                for: "limited",
                rights: LCPConsumableUserRights(print: 1, copy: 2),
                registered: false
            )
            let passphrases = InMemoryLCPPassphraseRepository()
            try await passphrases.addPassphrase("hash-a", userID: "current-user", provider: "https://current")

            let result = try await LCPSQLiteMigrator(
                licenseRepository: licenses,
                passphraseRepository: passphrases
            ).migrate(from: fixture.databaseURL)

            #expect(result.licenses == counts(migrated: 2, skipped: 1))
            #expect(result.passphrases == counts(migrated: 2, skipped: 1))
            #expect(result.isDatabaseDeleted)

            #expect(try await licenses.rights(for: "limited") == [1, 2])
            #expect(try await !licenses.isDeviceRegistered(for: "limited"))
            #expect(try await licenses.rights(for: "consumed") == [0, 0])
            #expect(try await licenses.isDeviceRegistered(for: "unlimited"))

            #expect(try await passphrases.passphrasesMatching(userID: "current-user", provider: "https://current") == ["hash-a"])
            #expect(try await passphrases.passphrasesMatching(userID: nil, provider: "https://b") == ["hash-b"])
            #expect(try await Set(passphrases.passphrases()) == ["hash-a", "hash-b", "hash-c"])
        }

        struct PartialDatabase: Sendable, CustomTestStringConvertible {
            let name: String
            var statements: [String] = []
            var licenses = 0
            var passphrases = 0

            var testDescription: String {
                name
            }
        }

        @Test(arguments: [
            PartialDatabase(
                name: "only the licenses",
                statements: [licensesTable, insertLicense],
                licenses: 1
            ),
            PartialDatabase(
                name: "only the passphrases",
                statements: [transactionsTable, insertPassphrase],
                passphrases: 1
            ),
            PartialDatabase(name: "an empty file"),
        ])
        func missingTableIsEmpty(_ example: PartialDatabase) async throws {
            if example.statements.isEmpty {
                try Data().write(to: fixture.databaseURL.url)
            } else {
                try fixture.createDatabase(example.statements)
            }

            let result = try await fixture.migrate()

            #expect(result.licenses == counts(migrated: example.licenses))
            #expect(result.passphrases == counts(migrated: example.passphrases))
            #expect(result.isDatabaseDeleted)
        }

        @Test func missingFileIsIgnored() async throws {
            let result = try await fixture.migrate()

            #expect(result.isSuccess)
            #expect(result.licenses == counts())
            #expect(result.passphrases == counts())
            #expect(!result.isDatabaseDeleted)
            #expect(try fixture.files().isEmpty)
        }

        @Test func newestDuplicatePassphraseWins() async throws {
            try fixture.createDatabase(
                transactionsTable,
                """
                INSERT INTO "Transactions" ("licenseId", "origin", "userId", "passphrase") VALUES
                    ('1', 'https://z-oldest', 'z-oldest', 'hash'),
                    ('2', 'https://old', 'old', 'hash'),
                    ('3', 'https://other', 'other', 'other-hash'),
                    ('4', 'https://newest', 'newest', 'hash');
                """
            )

            let result = try await fixture.migrate()

            #expect(result.passphrases == counts(migrated: 2))
            #expect(try fixture.storedPassphrases() == [
                StoredPassphrase(passphraseHash: "hash", provider: "https://newest", userID: "newest"),
                StoredPassphrase(passphraseHash: "other-hash", provider: "https://other", userID: "other"),
            ])
        }

        @Test func existingItemsAreNotOverwritten() async throws {
            try fixture.createSampleDatabase()
            let databaseContent = try Data(contentsOf: fixture.databaseURL.url)

            let firstResult = try await fixture.migrate(deleteDatabase: false)
            #expect(firstResult.licenses == counts(migrated: 1))
            #expect(firstResult.passphrases == counts(migrated: 1))

            try await fixture.licenses.updateUserRights(for: "license") { rights in
                rights.print = 1
                rights.copy = 2
            }
            try await fixture.licenses.registerDevice(for: "license")
            try await fixture.passphrases.addPassphrase("hash", userID: "new-user", provider: "https://new-provider")

            let secondResult = try await fixture.migrate(deleteDatabase: false)

            #expect(secondResult.isSuccess)
            #expect(secondResult.licenses == counts(skipped: 1))
            #expect(secondResult.passphrases == counts(skipped: 1))
            #expect(try await fixture.licenses.rights(for: "license") == [1, 2])
            #expect(try await fixture.licenses.isDeviceRegistered(for: "license"))
            #expect(try fixture.storedPassphrases() == [
                StoredPassphrase(passphraseHash: "hash", provider: "https://new-provider", userID: "new-user"),
            ])
            #expect(try Data(contentsOf: fixture.databaseURL.url) == databaseContent)
        }
    }

    struct Failing {
        private let fixture = Fixture()

        @Test func failedRowsDoNotStopTheMigration() async throws {
            try fixture.createDatabase(
                licensesTable,
                transactionsTable,
                """
                INSERT INTO "Licenses" ("id", "printsLeft") VALUES ('corrupt', 1), ('valid', 2);
                INSERT INTO "Transactions" ("licenseId", "origin", "passphrase") VALUES
                    ('1', '', 'corrupt-hash'),
                    ('2', '', 'valid-hash');
                """
            )
            // An item which can't be decoded makes the import of its row fail.
            let garbage = Data("garbage".utf8)
            try fixture.licensesKeychain.save(data: garbage, forKey: "corrupt")
            try fixture.passphrasesKeychain.save(data: garbage, forKey: "corrupt-hash")

            let result = try await fixture.migrate()

            #expect(!result.isSuccess)
            #expect(result.licenses == counts(migrated: 1, failed: 1))
            #expect(result.passphrases == counts(migrated: 1, failed: 1))
            #expect(!result.isDatabaseDeleted)
            #expect(try fixture.files() == ["lcpdatabase.sqlite"])
            #expect(try await fixture.licenses.userRights(for: "valid").print == 2)
            #expect(try await fixture.passphrases.passphrases() == ["valid-hash"])
        }

        @Test func unreadablePassphraseRepositoryFailsAllPassphrases() async throws {
            try fixture.copyDatabase(fromReadium: "3.11.1")

            let result = try await LCPSQLiteMigrator(
                licenseRepository: fixture.licenses,
                passphraseRepository: UnreadablePassphraseRepository()
            ).migrate(from: fixture.databaseURL)

            #expect(result.licenses == counts(migrated: 3))
            #expect(result.passphrases == counts(failed: 3))
            #expect(!result.isDatabaseDeleted)
            #expect(try fixture.files() == ["lcpdatabase.sqlite"])
        }

        @Test func interruptedWriteThrows() async throws {
            // Copies the database and its journal in the middle of a
            // transaction, as if the app was killed. The pages are flushed
            // first: until then, the database is intact and SQLite ignores the
            // journal.
            let source = fixture.folder.appendingPathComponent("source.sqlite")
            try withDatabase(at: source) { database in
                try execute(licensesTable, in: database)
                try execute(insertLicense, in: database)
                try execute("BEGIN IMMEDIATE", in: database)
                try execute(#"UPDATE "Licenses" SET "printsLeft" = 0"#, in: database)
                try #require(sqlite3_db_cacheflush(database) == SQLITE_OK)

                for suffix in ["", "-journal"] {
                    try FileManager.default.copyItem(
                        atPath: source.path + suffix,
                        toPath: fixture.databaseURL.path + suffix
                    )
                }
                try execute("ROLLBACK", in: database)
            }
            try FileManager.default.removeItem(at: source)

            let contentBefore = try fixture.contents()
            #expect(contentBefore.keys.sorted() == ["lcpdatabase.sqlite", "lcpdatabase.sqlite-journal"])

            // SQLITE_READONLY_ROLLBACK
            try await expectDatabaseError(from: fixture, code: SQLITE_READONLY | (3 << 8))

            #expect(try fixture.contents() == contentBefore)
        }

        @Test func invalidFileThrows() async throws {
            try Data(repeating: 0x41, count: 4096).write(to: fixture.databaseURL.url)
            let contentBefore = try fixture.contents()

            try await expectDatabaseError(from: fixture, code: SQLITE_NOTADB)

            #expect(try fixture.contents() == contentBefore)
        }

        @Test func unexpectedSchemaThrowsBeforeImporting() async throws {
            try fixture.createDatabase(
                licensesTable,
                insertLicense,
                #"CREATE TABLE "Transactions" ("unknown" TEXT)"#
            )

            try await expectDatabaseError(from: fixture, code: SQLITE_ERROR)

            #expect(try fixture.licensesKeychain.allKeys().isEmpty)
            #expect(try fixture.files() == ["lcpdatabase.sqlite"])
        }
    }

    struct Deleting {
        private let fixture = Fixture()

        @Test func deletesTheDatabaseByDefault() async throws {
            try fixture.createSampleDatabase(withSideFiles: true)

            let result = try await fixture.migrate()

            #expect(result.isDatabaseDeleted)
            #expect(try fixture.files().isEmpty)
        }

        @Test func deletesTheDatabaseWithSkippedRows() async throws {
            try fixture.createSampleDatabase(withSideFiles: true)
            try await fixture.licenses.importLicenseRights(
                for: "license",
                rights: LCPConsumableUserRights(print: 1, copy: 1),
                registered: false
            )

            let result = try await fixture.migrate()

            #expect(result.licenses == counts(skipped: 1))
            #expect(result.isDatabaseDeleted)
            #expect(try fixture.files().isEmpty)
        }

        @Test func keepsTheDatabaseOnDemand() async throws {
            try fixture.createSampleDatabase(withSideFiles: true)
            let filesBefore = try fixture.files()

            let result = try await fixture.migrate(deleteDatabase: false)

            #expect(result.isSuccess)
            #expect(!result.isDatabaseDeleted)
            #expect(filesBefore.count == 4)
            #expect(try fixture.files() == filesBefore)
        }

        @Test func clearedRepositoriesStayEmpty() async throws {
            try fixture.createSampleDatabase()
            _ = try await fixture.migrate()
            try await fixture.licenses.clear()
            try await fixture.passphrases.clear()

            let result = try await fixture.migrate()

            #expect(result.licenses == counts())
            #expect(result.passphrases == counts())
            #expect(try fixture.licensesKeychain.allKeys().isEmpty)
            #expect(try fixture.passphrasesKeychain.allKeys().isEmpty)
        }

        @Test func failedDeletionIsReported() async throws {
            try fixture.createSampleDatabase()
            // A file can't be deleted from a read-only folder.
            try fixture.setFolderPermissions(0o555)
            defer { try? fixture.setFolderPermissions(0o755) }

            let result = try await fixture.migrate()

            #expect(result.isSuccess)
            #expect(result.licenses == counts(migrated: 1))
            #expect(result.passphrases == counts(migrated: 1))
            #expect(!result.isDatabaseDeleted)
            #expect(try fixture.files() == ["lcpdatabase.sqlite"])
        }
    }
}

// MARK: - Helpers

// The statements run by SQLite.swift in the repositories of Readium 3.x.

private nonisolated let licensesTable = """
CREATE TABLE IF NOT EXISTS "Licenses" ("id" TEXT NOT NULL UNIQUE, "printsLeft" INTEGER, "copiesLeft" INTEGER);
ALTER TABLE "Licenses" ADD COLUMN "registered" INTEGER NOT NULL DEFAULT (0);
PRAGMA user_version = 2;
"""

private nonisolated let transactionsTable = """
CREATE TABLE IF NOT EXISTS "Transactions" ("licenseId" TEXT NOT NULL, "origin" TEXT NOT NULL, "userId" TEXT, "passphrase" TEXT NOT NULL);
"""

private nonisolated let insertLicense = """
INSERT INTO "Licenses" ("id", "printsLeft", "copiesLeft") VALUES ('license', 10, 100);
"""

private nonisolated let insertPassphrase = """
INSERT INTO "Transactions" ("licenseId", "origin", "userId", "passphrase") VALUES ('license', 'https://provider', 'user', 'hash');
"""

/// The part of the Keychain items of `LCPKeychainPassphraseRepository` which is
/// migrated.
private nonisolated struct StoredPassphrase: Decodable, Equatable {
    let passphraseHash: String
    let provider: String?
    let userID: String?
}

private nonisolated struct SQLiteError: Error {
    let message: String
}

private nonisolated func counts(
    migrated: Int = 0,
    skipped: Int = 0,
    failed: Int = 0
) -> LCPSQLiteMigrator.Result.Counts {
    LCPSQLiteMigrator.Result.Counts(migrated: migrated, skipped: skipped, failed: failed)
}

private nonisolated func licenseDocument(id: String, print: Int, copy: Int) throws -> LicenseDocument {
    try LicenseDocument(data: Data("""
    {
        "provider": "https://provider",
        "id": "\(id)",
        "issued": "2024-01-01T00:00:00Z",
        "encryption": {
            "profile": "http://readium.org/lcp/basic-profile",
            "content_key": {
                "algorithm": "http://www.w3.org/2001/04/xmlenc#aes256-cbc",
                "encrypted_value": "dGVzdA=="
            },
            "user_key": {
                "algorithm": "http://www.w3.org/2001/04/xmlenc#sha256",
                "text_hint": "Hint",
                "key_check": "dGVzdA=="
            }
        },
        "links": [
            {"rel": "publication", "href": "https://test.com/publication", "type": "application/epub+zip"},
            {"rel": "hint", "href": "https://test.com/hint", "type": "text/html"}
        ],
        "rights": {"print": \(print), "copy": \(copy)},
        "signature": {
            "algorithm": "http://www.w3.org/2001/04/xmldsig-more#ecdsa-sha256",
            "certificate": "dGVzdA==",
            "value": "dGVzdA=="
        }
    }
    """.utf8))
}

private extension LCPLicenseRepository {
    /// Remaining prints and copies, `nil` meaning unlimited.
    func rights(for id: LicenseDocument.ID) async throws -> [Int?] {
        let rights = try await userRights(for: id)
        return [rights.print, rights.copy]
    }
}

/// A repository whose content can't be read.
private struct UnreadablePassphraseRepository: LCPPassphraseRepository {
    struct ReadError: Error {}

    func passphrasesMatching(userID: User.ID?, provider: LicenseDocument.Provider) async throws -> [LCPPassphraseHash] {
        throw ReadError()
    }

    func passphrases() async throws -> [LCPPassphraseHash] {
        throw ReadError()
    }

    func addPassphrase(_ hash: LCPPassphraseHash, userID: User.ID?, provider: LicenseDocument.Provider?) async throws {
        Issue.record("Nothing must be added when the existing passphrases are unknown")
    }
}

private nonisolated func withDatabase(at url: URL, _ block: (OpaquePointer?) throws -> Void) throws {
    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    guard sqlite3_open(url.path, &database) == SQLITE_OK else {
        throw SQLiteError(message: String(cString: sqlite3_errmsg(database)))
    }
    try block(database)
}

private nonisolated func execute(_ sql: String, in database: OpaquePointer?) throws {
    guard sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK else {
        throw SQLiteError(message: String(cString: sqlite3_errmsg(database)))
    }
}

/// Expects the migration of the `fixture` to throw a database error with the
/// given SQLite result `code`.
private nonisolated func expectDatabaseError(
    from fixture: Fixture,
    code: Int32,
    sourceLocation: SourceLocation = #_sourceLocation
) async throws {
    let error = await #expect(throws: LCPSQLiteMigratorError.self, sourceLocation: sourceLocation) {
        try await fixture.migrate()
    }
    switch try #require(error, sourceLocation: sourceLocation) {
    case let .database(actualCode, _):
        #expect(actualCode == code, sourceLocation: sourceLocation)
    }
}

/// A temporary folder for the legacy database, and repositories using their own
/// Keychain services. Everything is removed at the end of the test.
private final nonisolated class Fixture: Sendable {
    let folder: URL
    let databaseURL: FileURL

    let licenses: LCPKeychainLicenseRepository
    let passphrases: LCPKeychainPassphraseRepository
    let licensesKeychain: Keychain
    let passphrasesKeychain: Keychain

    init() {
        let id = UUID().uuidString
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("lcp-migrator-\(id)", isDirectory: true)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        databaseURL = FileURL(url: folder.appendingPathComponent("lcpdatabase.sqlite"))!

        let licensesService = "org.readium.lcp.licenses.test.\(id)"
        licenses = LCPKeychainLicenseRepository(serviceName: licensesService)
        licensesKeychain = Keychain(serviceName: licensesService, synchronizable: false)

        let passphrasesService = "org.readium.lcp.passphrases.test.\(id)"
        passphrases = LCPKeychainPassphraseRepository(serviceName: passphrasesService, synchronizable: false)
        passphrasesKeychain = Keychain(serviceName: passphrasesService, synchronizable: false)
    }

    deinit {
        try? licensesKeychain.deleteAll()
        try? passphrasesKeychain.deleteAll()
        try? FileManager.default.removeItem(at: folder)
    }

    func createDatabase(_ statements: String...) throws {
        try createDatabase(statements)
    }

    func createDatabase(_ statements: [String]) throws {
        try withDatabase(at: databaseURL.url) { database in
            for statement in statements {
                try execute(statement, in: database)
            }
        }
    }

    /// Copies the database created with the given 3.x `version` of Readium.
    func copyDatabase(fromReadium version: String) throws {
        let source = try #require(Bundle(for: Fixture.self)
            .url(forResource: "lcpdatabase-\(version)", withExtension: "sqlite"))
        try FileManager.default.copyItem(at: source, to: databaseURL.url)
    }

    /// Creates a database with one license and one passphrase.
    ///
    /// The optional side files are empty, SQLite ignores them.
    func createSampleDatabase(withSideFiles: Bool = false) throws {
        try createDatabase(licensesTable, insertLicense, transactionsTable, insertPassphrase)
        if withSideFiles {
            for suffix in ["-journal", "-wal", "-shm"] {
                try Data().write(to: URL(fileURLWithPath: databaseURL.path + suffix))
            }
        }
    }

    func migrate(deleteDatabase: Bool = true) async throws -> LCPSQLiteMigrator.Result {
        try await LCPSQLiteMigrator(
            licenseRepository: licenses,
            passphraseRepository: passphrases
        ).migrate(from: databaseURL, deleteDatabase: deleteDatabase)
    }

    /// Names of the files in the folder of the database.
    func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    /// Contents of the files in the folder of the database, by name.
    func contents() throws -> [String: Data] {
        try files().reduce(into: [:]) { contents, name in
            contents[name] = try Data(contentsOf: folder.appendingPathComponent(name))
        }
    }

    func setFolderPermissions(_ permissions: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: folder.path)
    }

    /// Passphrases in the Keychain, sorted by hash.
    func storedPassphrases() throws -> [StoredPassphrase] {
        try passphrasesKeychain.allItems().values
            .map { try JSONDecoder().decode(StoredPassphrase.self, from: $0) }
            .sorted { $0.passphraseHash < $1.passphraseHash }
    }
}
