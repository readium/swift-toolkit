//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

/// Readium toolkit version — bump this when releasing a new version, then run `make podspecs`.
let version = "4.0.0-alpha.3"

/// Minimum iOS deployment target shared by all modules.
let iosTarget = "15.0"

/// Swift version requirement shared by all modules.
let swiftVersion = "6.0"

/// Swift package name (from Package.swift). All modules share this so that `package` access
/// level works across module boundaries, matching the SPM build behaviour.
let packageName = "Readium"

// MARK: - Data model

struct ModuleSpec {
    let name: String
    /// Path to source files, relative to the repo root (e.g. "Sources/Shared").
    let sourcePath: String
    let summary: String
    var frameworks: [String] = []
    var libraries: [String] = []
    var xcconfig: [String: String] = [:]
    /// Key = bundle name, values = glob patterns relative to repo root.
    var resourceBundles: [String: [String]] = [:]
    var dependencies: [Dependency] = []
}

enum Dependency {
    /// A sibling Readium pod at the same version (e.g. `~> 3.7.0`).
    case readium(String)
    /// An external pod with an explicit version constraint.
    case pod(String, String)
}

// MARK: - Module Definitions (ordered by podspec push order)

let modules: [ModuleSpec] = [
    ModuleSpec(
        name: "ReadiumShared",
        sourcePath: "Sources/Shared",
        summary: "Readium Shared",
        frameworks: ["CoreServices"],
        libraries: ["xml2"],
        xcconfig: ["HEADER_SEARCH_PATHS": "$(SDKROOT)/usr/include/libxml2"],
        resourceBundles: ["ReadiumShared": ["Sources/Shared/Resources/**"]],
        dependencies: [
            .pod("Minizip", "~> 1.0.0"),
            // SwiftSoup's podspec is stuck at 2.11.
            .pod("SwiftSoup", "~> 2.11.0"),
            .pod("ReadiumFuzi", "~> 4.0.1"),
            .pod("ReadiumZIPFoundation", "~> 3.0.1"),
        ]
    ),
    ModuleSpec(
        name: "ReadiumStreamer",
        sourcePath: "Sources/Streamer",
        summary: "Readium Streamer",
        libraries: ["z", "xml2"],
        xcconfig: ["HEADER_SEARCH_PATHS": "$(SDKROOT)/usr/include/libxml2"],
        dependencies: [
            .readium("ReadiumShared"),
            .pod("ReadiumFuzi", "~> 4.0.1"),
        ]
    ),
    ModuleSpec(
        name: "ReadiumNavigator",
        sourcePath: "Sources/Navigator",
        summary: "Readium Navigator",
        resourceBundles: ["ReadiumNavigator": [
            "Sources/Navigator/Resources/**",
            "Sources/Navigator/EPUB/Assets",
        ]],
        dependencies: [
            .readium("ReadiumShared"),
            // SwiftSoup's podspec is stuck at 2.11.
            .pod("SwiftSoup", "~> 2.11.0"),
        ]
    ),
    ModuleSpec(
        name: "ReadiumOPDS",
        sourcePath: "Sources/OPDS",
        summary: "Readium OPDS",
        xcconfig: ["HEADER_SEARCH_PATHS": "$(SDKROOT)/usr/include/libxml2"],
        dependencies: [
            .readium("ReadiumShared"),
            .pod("ReadiumFuzi", "~> 4.0.1"),
        ]
    ),
    ModuleSpec(
        name: "ReadiumLCP",
        sourcePath: "Sources/LCP",
        summary: "Readium LCP",
        xcconfig: ["HEADER_SEARCH_PATHS": "$(SDKROOT)/usr/include/libxml2"],
        resourceBundles: ["ReadiumLCP": [
            "Sources/LCP/Resources/**",
            "Sources/LCP/**/*.xib",
        ]],
        dependencies: [
            .readium("ReadiumShared"),
            .pod("ReadiumZIPFoundation", "~> 3.0.1"),
        ]
    ),
    ModuleSpec(
        name: "ReadiumAdapterLCPSQLite",
        sourcePath: "Sources/Adapters/LCPSQLite",
        summary: "Migrates the LCP data saved by Readium 3.x in SQLite to the Keychain",
        libraries: ["sqlite3"],
        xcconfig: ["HEADER_SEARCH_PATHS": "$(SDKROOT)/usr/include/libxml2"],
        dependencies: [
            .readium("ReadiumShared"),
            .readium("ReadiumLCP"),
        ]
    ),
]
