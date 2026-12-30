//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
import ReadiumAdapterLCPSQLite
@testable import ReadiumLCP

actor InMemoryLCPLicenseRepository: LCPLicenseRepository, LCPLicenseRightsImporter {
    private var licenses: [LicenseDocument.ID: LicenseDocument] = [:]
    private var registeredDevices: Set<LicenseDocument.ID> = []
    private var rights: [LicenseDocument.ID: LCPConsumableUserRights] = [:]

    func addLicense(_ licenseDocument: LicenseDocument) async throws {
        licenses[licenseDocument.id] = licenseDocument
        if rights[licenseDocument.id] == nil {
            rights[licenseDocument.id] = LCPConsumableUserRights(
                print: licenseDocument.rights.print,
                copy: licenseDocument.rights.copy
            )
        }
    }

    func license(for id: LicenseDocument.ID) async throws -> LicenseDocument? {
        licenses[id]
    }

    func isDeviceRegistered(for id: LicenseDocument.ID) async throws -> Bool {
        registeredDevices.contains(id)
    }

    func registerDevice(for id: LicenseDocument.ID) async throws {
        registeredDevices.insert(id)
    }

    func userRights(for id: LicenseDocument.ID) async throws -> LCPConsumableUserRights {
        rights[id] ?? LCPConsumableUserRights(print: nil, copy: nil)
    }

    func updateUserRights<T: Sendable>(
        for id: LicenseDocument.ID,
        with changes: @Sendable (inout LCPConsumableUserRights) throws -> T
    ) async throws -> T {
        var current = rights[id] ?? LCPConsumableUserRights(print: nil, copy: nil)
        let result = try changes(&current)
        rights[id] = current
        return result
    }

    func importLicenseRights(
        for licenseID: LicenseDocument.ID,
        rights: LCPConsumableUserRights,
        registered: Bool
    ) async throws -> Bool {
        guard self.rights[licenseID] == nil else {
            return false
        }
        self.rights[licenseID] = rights
        if registered {
            registeredDevices.insert(licenseID)
        }
        return true
    }
}
