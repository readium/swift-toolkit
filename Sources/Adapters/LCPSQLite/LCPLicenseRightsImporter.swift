//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
@_spi(LCPMigration) import ReadiumLCP

/// A license repository which can store the rights of a license without its
/// ``LicenseDocument``.
///
/// Readium 3.x didn't save the license documents in its SQLite database.
/// Implement this protocol in your custom ``LCPLicenseRepository`` to use it
/// with ``LCPSQLiteMigrator``.
public protocol LCPLicenseRightsImporter: Sendable {
    /// Imports the consumable rights and the device registration status of a
    /// license, without its document.
    ///
    /// ## Implementation notes:
    ///
    /// * If the license already exists in the repository, you **must** leave it
    /// untouched and return `false`.
    /// * Until the document is added, `license(for:)` returns `nil` but the
    /// other APIs of ``LCPLicenseRepository`` must work with this license.
    /// * `addLicense(_:)` is called when the publication is opened. It must add
    /// the document **without overwriting** the imported rights and
    /// registration status.
    ///
    /// - Parameters:
    ///   - licenseID: The license identifier.
    ///   - rights: The remaining consumable rights.
    ///   - registered: Whether the device is registered for this license.
    /// - Returns: Whether the license was imported.
    func importLicenseRights(
        for licenseID: LicenseDocument.ID,
        rights: LCPConsumableUserRights,
        registered: Bool
    ) async throws -> Bool
}

extension LCPKeychainLicenseRepository: LCPLicenseRightsImporter {}
