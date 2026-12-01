//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

@testable import ReadiumNavigator
import ReadiumShared
import Testing
import TestSupport
import UIKit

extension CharacterWidthResolverTests {
    /// Each case renders 100 `0` and 100 水 in a real navigator, with the
    /// Readium CSS stylesheets and properties and the patch of the device (a
    /// `zoom` on `body` on iPad, `-webkit-text-size-adjust` on iPhone).
    ///
    /// As each navigator takes about 2 seconds to load in the simulator, the
    /// suite only runs when the `READIUM_CHARWIDTH_TESTS` environment variable
    /// is `1`. `xcodebuild` forwards the `TEST_RUNNER_` variables to the test
    /// process without the prefix. Run it on its own, as its web views slow
    /// down the timing sensitive tests, such as the audio navigator ones, and
    /// on both devices, from the root of the repository:
    ///
    /// ```sh
    /// # iPad
    /// TEST_RUNNER_READIUM_CHARWIDTH_TESTS=1 scripts/test.sh ReadiumNavigatorTests/CharacterWidthResolverTests/WebKit
    /// # iPhone
    /// TEST_RUNNER_READIUM_CHARWIDTH_TESTS=1 xcodebuild test -project Playground/Playground.xcodeproj -scheme Playground \
    ///     -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
    ///     -only-testing:ReadiumNavigatorTests/CharacterWidthResolverTests/WebKit
    /// ```
    @MainActor @Suite(
        "A character rendered by WebKit",
        .enabled(if: ProcessInfo.processInfo.environment["READIUM_CHARWIDTH_TESTS"] == "1", "Set READIUM_CHARWIDTH_TESTS=1 to compare with WebKit")
    ) struct WebKit {
        /// Preferences rendered in the navigator, with the given font family
        /// declarations.
        struct Rendering: Sendable, CustomTestStringConvertible {
            let name: String
            var declarations: [AnyHTMLFontFamilyDeclaration] = []
            let preferences: EPUBPreferences

            var testDescription: String {
                name
            }
        }

        /// The generic family `fantasy` is not tested: WebKit doesn't render
        /// it in Papyrus on iOS, nor in any font found in the installed ones.
        @Test("is as wide as measured by the resolver", arguments: [
            Rendering(name: "the publisher's fonts", preferences: EPUBPreferences()),
            // CJK allows a letter spacing.
            Rendering(name: "CJK, with letter spacing", preferences: EPUBPreferences(fontSize: 1.25, language: Language("ja"), letterSpacing: 0.1)),
            Rendering(name: "an installed family", preferences: EPUBPreferences(fontFamily: .palatino)),
            Rendering(name: "a condensed family", preferences: EPUBPreferences(fontFamily: "Avenir Next Condensed")),
            Rendering(name: "a demi bold face", preferences: EPUBPreferences(fontFamily: "Avenir Next", fontWeight: 1.5)),
            Rendering(name: "a bold face", preferences: EPUBPreferences(fontFamily: .iowanOldStyle, fontWeight: 1.75)),
            Rendering(name: "a width without condensed face in the family", preferences: EPUBPreferences(fontFamily: "Avenir Next", fontWidth: 0.8)),
            Rendering(name: "serif", preferences: EPUBPreferences(fontFamily: .serif)),
            Rendering(name: "sans-serif", preferences: EPUBPreferences(fontFamily: .sansSerif)),
            Rendering(name: "monospace", preferences: EPUBPreferences(fontFamily: .monospace)),
            Rendering(name: "cursive", preferences: EPUBPreferences(fontFamily: .cursive)),
            Rendering(name: "an unknown family, in Times", preferences: EPUBPreferences(fontFamily: "Unknown")),
            // Georgia, as Palatino is as wide as Times.
            Rendering(name: "a declared family without font files, in its installed alternate", declarations: [makeDeclaration(alternates: [.georgia])], preferences: EPUBPreferences(fontFamily: "Bookish")),
            Rendering(name: "an installed family without bold face, emboldened", preferences: EPUBPreferences(fontFamily: "Papyrus", fontWeight: 1.75)),
            Rendering(name: "system-ui", preferences: EPUBPreferences(fontFamily: "system-ui")),
            Rendering(name: "system-ui at 30%, below the minimum size of the zoom", preferences: EPUBPreferences(fontFamily: "system-ui", fontSize: 0.3)),
            Rendering(name: "system-ui at 75%, above the minimum size of the zoom", preferences: EPUBPreferences(fontFamily: "system-ui", fontSize: 0.75)),
            Rendering(name: "system-ui at 400%", preferences: EPUBPreferences(fontFamily: "system-ui", fontSize: 4)),
            Rendering(name: "system-ui with a heavier weight", preferences: EPUBPreferences(fontFamily: "system-ui", fontWeight: 1.75)),
            Rendering(name: "system-ui with a lighter weight", preferences: EPUBPreferences(fontFamily: "system-ui", fontWeight: 0.75)),
            Rendering(name: "system-ui with a width", preferences: EPUBPreferences(fontFamily: "system-ui", fontWidth: 0.8)),
            Rendering(name: "system-ui at 150% with letter spacing", preferences: EPUBPreferences(fontFamily: "system-ui", fontSize: 1.5, letterSpacing: 0.1)),
            Rendering(name: "ui-serif at 250%", preferences: EPUBPreferences(fontFamily: "ui-serif", fontSize: 2.5)),
            Rendering(name: "ui-monospace", preferences: EPUBPreferences(fontFamily: "ui-monospace")),
            Rendering(name: "ui-rounded", preferences: EPUBPreferences(fontFamily: "ui-rounded")),
            Rendering(name: "a declared family", declarations: [makeDeclaration(literataFaces)], preferences: EPUBPreferences(fontFamily: "Bookish")),
            Rendering(name: "the bold face of a declared family", declarations: [makeDeclaration(literataFaces)], preferences: EPUBPreferences(fontFamily: "Bookish", fontSize: 2.5, fontWeight: 1.75)),
            Rendering(name: "a declared family in lowercase", declarations: [makeDeclaration(literataFaces)], preferences: EPUBPreferences(fontFamily: "bookish")),
            // Not a synthetic bold of the regular face of the first declaration.
            Rendering(name: "the bold face of a second declaration", declarations: splitLiterata, preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.75)),
            Rendering(name: "a declared family with only an italic face", declarations: [makeDeclaration(fontFace("LiterataFixture-Italic.ttf", style: .italic))], preferences: EPUBPreferences(fontFamily: "Bookish")),
            Rendering(name: "a declared face emboldened at 600", declarations: [makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: .normal))], preferences: EPUBPreferences(fontFamily: "Bookish", fontSize: 0.75, fontWeight: 1.5)),
            Rendering(name: "a declared face not emboldened at 500", declarations: [makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: .normal))], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.25)),
            Rendering(name: "a static font without font-weight, emboldened at 700", declarations: [makeDeclaration(fontFace("LiterataFixture-Regular.ttf"))], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.75)),
            Rendering(name: "a static bold font without font-weight, emboldened at 700", declarations: [makeDeclaration(fontFace("LiterataFixture-Bold.ttf"))], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.75)),
            Rendering(name: "a rule without descriptors, matched as normal", declarations: [makeDeclaration(fontFace("LiterataFixture-Bold.ttf"), fontFace("LiterataFixture-Regular.ttf", weight: .bold))], preferences: EPUBPreferences(fontFamily: "Bookish")),
            Rendering(name: "the last of equally close rules", declarations: [makeDeclaration(fontFace("LiterataFixture-Regular.ttf"), fontFace("LiterataFixture-Bold.ttf"))], preferences: EPUBPreferences(fontFamily: "Bookish")),
            Rendering(name: "a heavier weight on a variable font without font-weight", declarations: [variableLiterata(weight: nil)], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.75)),
            Rendering(name: "a lighter weight on a variable font without font-weight", declarations: [variableLiterata(weight: nil)], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 0.75)),
            Rendering(name: "a variable font limited by font-weight, emboldened", declarations: [variableLiterata(weight: .standard(.normal))], preferences: EPUBPreferences(fontFamily: "Bookish", fontWeight: 1.75)),
            Rendering(name: "the width axis of a variable font", declarations: [openSans(weight: .variable(300 ... 800))], preferences: EPUBPreferences(fontFamily: "Bookish", fontWidth: 0.75)),
        ])
        func rendering(_ rendering: Rendering) async throws {
            let probe = try await renderProbe(rendering)
            let settings = probe.settings
            let isCJK = settings.cssLayout.stylesheets.isCJK
            let bodyZoom = ReadiumCSS.bodyZoom(fontSize: settings.fontSize, userInterfaceIdiom: UIDevice.current.userInterfaceIdiom)

            // The rects are in points, with the `zoom` on `body`.
            #expect(probe.scale == 1)
            #expect(abs(probe.rulerWidth - 100 * bodyZoom) < 0.01)

            // Same inputs as `EPUBNavigatorViewModel.characterWidth(with:)`.
            let expected = CharacterWidthResolver(fontFamilyDeclarations: rendering.declarations).characterWidth(
                in: CharacterWidthResolver.Font(family: settings.fontFamily, fontWeight: settings.fontWeight, fontWidth: settings.fontWidth, fontSize: settings.fontSize),
                letterSpacing: settings.isApplicable(\.letterSpacing) ? settings.letterSpacing : nil,
                bodyZoom: bodyZoom,
                isCJK: isCJK
            )
            // A `0` is half-width with the CJK stylesheets, which count
            // full-width ideographs instead.
            let rendered = isCJK ? probe.ideographWidth : probe.zeroWidth
            #expect(abs(expected - rendered) / rendered < 0.01, "resolver \(expected), WebKit \(rendered)")
        }
    }
}

// MARK: - Helpers

/// The probe as rendered in the navigator.
private struct RenderedProbe {
    let settings: EPUBSettings
    /// Width of one `0`, in the units of the rects.
    let zeroWidth: Double
    /// Width of one full-width ideograph, in the units of the rects.
    let ideographWidth: Double
    /// Width of the 100px ruler, in the units of the rects.
    let rulerWidth: Double
    /// Scale of the visual viewport.
    let scale: Double
}

/// Renders the probe fixture in a navigator with the preferences of
/// `rendering`, once its fonts are loaded.
///
/// The preferences are given to the navigator configuration, which injects
/// them in the HTML. Submitting them after the navigator loaded is not
/// reliable: the CSS properties are sometimes never applied, when the page
/// reloads at the same time.
@MainActor private func renderProbe(_ rendering: CharacterWidthResolverTests.WebKit.Rendering) async throws -> RenderedProbe {
    let href = AnyURL(string: "probe.xhtml")!
    let publication = Publication(
        manifest: Manifest(
            metadata: Metadata(title: "Line length probe"),
            readingOrder: [Link(href: href.string, mediaType: .xhtml)]
        ),
        container: SingleResourceContainer(resource: FileResource(file: Fixtures(path: "LineLength").url(for: "probe.xhtml")), at: href)
    )
    let navigator = try EPUBNavigatorViewController(
        publication: publication,
        initialLocation: nil,
        config: .init(preferences: rendering.preferences, fontFamilyDeclarations: rendering.declarations)
    )
    let delegate = NavigatorDelegate()
    navigator.delegate = delegate

    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
    window.rootViewController = navigator
    window.isHidden = false
    defer {
        window.isHidden = true
        window.rootViewController = nil
    }

    try #require(await delegate.locations.first(within: .testTimeout) != nil)

    // The spread's web view is private to the navigator, and its public
    // `evaluateJavaScript(_:)` doesn't await promises such as
    // `document.fonts.ready`, so the font status is polled instead. The rects
    // are read first, as the layout they trigger is what requests the web
    // fonts: before it, the status can be `loaded` with the fonts of the
    // previous layout.
    let result = try #require(try await poll { () -> [String: Any]? in
        try await navigator.evaluateJavaScript("""
        (function() {
          const zerosWidth = document.getElementById('zeros').getBoundingClientRect().width;
          const ideographsWidth = document.getElementById('ideographs').getBoundingClientRect().width;
          if (document.fonts.status !== 'loaded') {
            return null;
          }
          return {
            zeroWidth: zerosWidth / 100,
            ideographWidth: ideographsWidth / 100,
            rulerWidth: document.getElementById('ruler').getBoundingClientRect().width,
            scale: window.visualViewport.scale,
          };
        })()
        """).get() as? [String: Any]
    })

    return try RenderedProbe(
        settings: navigator.settings,
        zeroWidth: #require(result["zeroWidth"] as? Double),
        ideographWidth: #require(result["ideographWidth"] as? Double),
        rulerWidth: #require(result["rulerWidth"] as? Double),
        scale: #require(result["scale"] as? Double)
    )
}

/// Calls `condition` until it returns a value, or the test timeout expires.
/// An error thrown by `condition` stops the polling.
@MainActor private func poll<T>(_ condition: () async throws -> T?) async throws -> T? {
    let deadline = Date().addingTimeInterval(.testTimeout)
    while Date() < deadline {
        if let value = try await condition() {
            return value
        }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    return nil
}

@MainActor private final class NavigatorDelegate: EPUBNavigatorDelegate {
    let locations: AsyncStream<Locator>
    private let continuation: AsyncStream<Locator>.Continuation

    init() {
        (locations, continuation) = AsyncStream<Locator>.makeStream()
    }

    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        continuation.yield(locator)
    }

    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {
        Issue.record("Navigator error: \(error)")
    }

    func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: AnyURL, withError error: ReadError) {
        Issue.record("Failed to load \(href): \(error)")
    }
}

/// Returns a declaration of Bookish in the variable Literata Fixture, whose
/// `0` is wider with a heavier weight, with the given `font-weight`
/// descriptor.
private func variableLiterata(weight: CSSFontWeight?) -> AnyHTMLFontFamilyDeclaration {
    makeDeclaration(CSSFontFace(file: fontFixtures.url(for: "LiterataFixture-Variable.ttf"), weight: weight))
}
