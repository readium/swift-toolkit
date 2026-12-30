//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
import ReadiumLCP
import ReadiumShared
import SQLite3

/// Errors occurring in ``LCPSQLiteMigrator``.
public enum LCPSQLiteMigratorError: Error, Sendable {
    /// The legacy database exists but could not be read.
    ///
    /// `code` is an extended SQLite result code, see
    /// https://www.sqlite.org/rescode.html
    case database(code: Int32, message: String)
}

/// Migrates the LCP data saved by the SQLite repositories of Readium 3.x to the
/// repositories used by the app.
///
/// The migrator transfers the passphrases, the device registration status and
/// the remaining print and copy rights of the licenses.
///
/// Call ``migrate(from:deleteDatabase:)`` when the app launches, **before
/// opening any publication**. When a publication is opened first, its license
/// is stored in the repository and the migrator then skips it.
public struct LCPSQLiteMigrator: Loggable, Sendable {
    /// Outcome of a migration.
    public struct Result: Sendable, Equatable {
        /// Number of items by outcome.
        public struct Counts: Sendable, Equatable {
            /// Items added to the repository.
            public var migrated: Int = 0

            /// Items left as is, because they were already in the
            /// repository.
            public var skipped: Int = 0

            /// Items which could not be added to the repository.
            public var failed: Int = 0
        }

        /// Outcome for the licenses.
        public var licenses: Counts = .init()

        /// Outcome for the unique passphrases.
        public var passphrases: Counts = .init()

        /// Whether the legacy database was deleted by this migration.
        ///
        /// This is `false` when there was no database to migrate.
        public var isDatabaseDeleted: Bool = false

        /// No row failed to migrate.
        public var isSuccess: Bool {
            licenses.failed == 0 && passphrases.failed == 0
        }
    }

    /// Location of the database created by Readium 3.x:
    /// `Library/lcpdatabase.sqlite`.
    public static var legacyDatabaseURL: FileURL {
        FileURL(
            url: FileManager.default
                .urls(for: .libraryDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("lcpdatabase.sqlite", isDirectory: false)
        )!
    }

    private let licenseRepository: any LCPLicenseRepository & LCPLicenseRightsImporter
    private let passphraseRepository: any LCPPassphraseRepository

    /// Creates a migrator adding the legacy data to the given repositories.
    ///
    /// Use the same repositories as the ones given to the `LCPService`. A custom
    /// license repository must implement ``LCPLicenseRightsImporter``.
    public init(
        licenseRepository: any LCPLicenseRepository & LCPLicenseRightsImporter,
        passphraseRepository: any LCPPassphraseRepository
    ) {
        self.licenseRepository = licenseRepository
        self.passphraseRepository = passphraseRepository
    }

    /// Migrates the legacy database to the repositories.
    ///
    /// Does nothing when there is no legacy database, so you can call it every
    /// time the app launches. The items already in the repositories are never
    /// overwritten.
    ///
    /// The legacy database is deleted when no row failed to migrate. If you keep
    /// it with `deleteDatabase: false`, stop calling the migrator once it
    /// succeeded. Otherwise, the data you remove from the repositories, for
    /// example with `clear()`, will be imported again from the database.
    ///
    /// - Parameters:
    ///   - databaseURL: Location of the legacy database.
    ///   - deleteDatabase: Whether to delete the legacy database after a
    ///     migration without failures.
    /// - Throws: ``LCPSQLiteMigratorError`` when the database can't be read, in
    ///   which case nothing is migrated and the file is left untouched. This
    ///   happens for example when the app was killed in the middle of a write by
    ///   Readium 3.x (`SQLITE_READONLY_ROLLBACK`).
    @concurrent
    public func migrate(
        from databaseURL: FileURL = Self.legacyDatabaseURL,
        deleteDatabase: Bool = true
    ) async throws(LCPSQLiteMigratorError) -> Result {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            return Result()
        }

        // Everything is read before importing the first row, to not migrate
        // partially an unreadable database.
        let content = try LegacyContent(databaseURL: databaseURL)

        var result = Result()
        result.licenses = await migrate(content.licenses)
        result.passphrases = await migrate(content.passphrases)

        if deleteDatabase, result.isSuccess {
            result.isDatabaseDeleted = delete(databaseURL)
        }

        log(.info, "Migrated the legacy LCP database. Licenses: \(result.licenses). Passphrases: \(result.passphrases). Database deleted: \(result.isDatabaseDeleted)")

        return result
    }

    private func migrate(_ licenses: [LegacyContent.License]) async -> Result.Counts {
        var counts = Result.Counts()
        for license in licenses {
            do {
                let isImported = try await licenseRepository.importLicenseRights(
                    for: license.id,
                    rights: LCPConsumableUserRights(
                        print: license.printsLeft,
                        copy: license.copiesLeft
                    ),
                    registered: license.registered
                )
                if isImported {
                    counts.migrated += 1
                } else {
                    counts.skipped += 1
                }
            } catch {
                counts.failed += 1
                log(.error, "Failed to migrate the LCP license \(license.id): \(error)")
            }
        }
        return counts
    }

    private func migrate(_ passphrases: [LegacyContent.Passphrase]) async -> Result.Counts {
        var counts = Result.Counts()
        guard !passphrases.isEmpty else {
            return counts
        }

        let existingHashes: Set<LCPPassphraseHash>
        do {
            existingHashes = try await Set(passphraseRepository.passphrases())
        } catch {
            counts.failed = passphrases.count
            log(.error, "Failed to read the LCP passphrases already in the repository: \(error)")
            return counts
        }

        for passphrase in passphrases {
            // `addPassphrase()` would overwrite the user ID and provider.
            guard !existingHashes.contains(passphrase.hash) else {
                counts.skipped += 1
                continue
            }

            do {
                try await passphraseRepository.addPassphrase(
                    passphrase.hash,
                    userID: passphrase.userID,
                    provider: passphrase.provider
                )
                counts.migrated += 1
            } catch {
                counts.failed += 1
                // The hash is a secret, it must not be logged.
                log(.error, "Failed to migrate an LCP passphrase: \(error)")
            }
        }
        return counts
    }

    /// Deletes the database and its side files.
    ///
    /// - Returns: Whether the database itself was deleted.
    private func delete(_ databaseURL: FileURL) -> Bool {
        // The database goes first: if it can't be deleted, it is kept with its
        // side files, which might contain some of its data.
        do {
            try FileManager.default.removeItem(atPath: databaseURL.path)
        } catch {
            log(.error, "Failed to delete the legacy LCP database: \(error)")
            return false
        }

        for suffix in ["-journal", "-wal", "-shm"] {
            let path = databaseURL.path + suffix
            guard FileManager.default.fileExists(atPath: path) else {
                continue
            }
            do {
                try FileManager.default.removeItem(atPath: path)
            } catch {
                log(.warning, "Failed to delete a side file of the legacy LCP database: \(error)")
            }
        }

        return true
    }
}

/// Content of the database created by the SQLite repositories of Readium 3.x.
private struct LegacyContent {
    struct License {
        let id: LicenseDocument.ID
        /// `nil` means unlimited.
        let printsLeft: Int?
        /// `nil` means unlimited.
        let copiesLeft: Int?
        let registered: Bool
    }

    struct Passphrase {
        let hash: LCPPassphraseHash
        let provider: LicenseDocument.Provider?
        let userID: User.ID?
    }

    var licenses: [License] = []
    var passphrases: [Passphrase] = []

    init(databaseURL: FileURL) throws(LCPSQLiteMigratorError) {
        let connection = try SQLiteConnection(path: databaseURL.path)
        defer { connection.close() }

        if try connection.hasTable("Licenses") {
            licenses = try connection.query(
                "SELECT id, printsLeft, copiesLeft, registered FROM Licenses"
            ) { row in
                License(
                    id: row.string(at: 0) ?? "",
                    printsLeft: row.int(at: 1),
                    copiesLeft: row.int(at: 2),
                    registered: (row.int(at: 3) ?? 0) != 0
                )
            }
        }

        if try connection.hasTable("Transactions") {
            // A passphrase can have several rows: Readium 3.x added one for
            // each license, and from 3.10 every time a publication was opened.
            // With `MAX(rowid)`, SQLite takes the other columns from the newest
            // row of each group:
            // https://www.sqlite.org/lang_select.html#bareagg
            passphrases = try connection.query(
                "SELECT passphrase, origin, userId, MAX(rowid) FROM Transactions GROUP BY passphrase"
            ) { row in
                Passphrase(
                    hash: row.string(at: 0) ?? "",
                    // An unknown provider was saved as an empty string, because
                    // the column is not nullable.
                    provider: row.string(at: 1).flatMap { $0.isEmpty ? nil : $0 },
                    userID: row.string(at: 2)
                )
            }
        }
    }
}

/// Minimal read-only connection to a SQLite database.
private final class SQLiteConnection {
    /// A row of results, only valid until the next one is read.
    struct Row {
        fileprivate let statement: OpaquePointer?

        func string(at index: Int32) -> String? {
            sqlite3_column_text(statement, index).map { String(cString: $0) }
        }

        func int(at index: Int32) -> Int? {
            guard sqlite3_column_type(statement, index) != SQLITE_NULL else {
                return nil
            }
            return Int(sqlite3_column_int64(statement, index))
        }
    }

    private var handle: OpaquePointer?

    init(path: String) throws(LCPSQLiteMigratorError) {
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            // SQLite usually returns a handle even when it fails.
            let error = lastError()
            close()
            throw error
        }
        sqlite3_extended_result_codes(handle, 1)
    }

    func close() {
        sqlite3_close(handle)
        handle = nil
    }

    func hasTable(_ name: StaticString) throws(LCPSQLiteMigratorError) -> Bool {
        try !query("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = '\(name)'") { _ in true }.isEmpty
    }

    func query<T>(_ sql: String, transform: (Row) -> T) throws(LCPSQLiteMigratorError) -> [T] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            throw lastError()
        }

        var rows: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                rows.append(transform(Row(statement: statement)))
            case SQLITE_DONE:
                return rows
            default:
                throw lastError()
            }
        }
    }

    private func lastError() -> LCPSQLiteMigratorError {
        .database(
            code: sqlite3_extended_errcode(handle),
            message: String(cString: sqlite3_errmsg(handle))
        )
    }
}
