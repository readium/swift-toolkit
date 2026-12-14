//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreGraphics
@testable import ReadiumNavigator
import ReadiumShared
import Testing
import UIKit

/// Width of a `0` in Iowan Old Style at 16pt, close to the width of a
/// character measured by the navigator at a 100% font size: 65 of them
/// measure 578pt, so 8.8923pt each.
private let iowanWidth = 578.0 / 65

/// Checks the number of columns of `layout`, and its line length with a
/// tolerance for the floating-point errors.
private func expectLayout(
    _ layout: LayoutResolver.Layout,
    _ expected: LayoutResolver.Layout,
    sourceLocation: SourceLocation = #_sourceLocation
) {
    #expect(layout.colCount == expected.colCount, sourceLocation: sourceLocation)
    #expect(abs(layout.lineLength - expected.lineLength) < 0.001, sourceLocation: sourceLocation)
}

struct LayoutResolverTests {
    let resolver = LayoutResolver()

    /// Fixture width of a character, so that the line lengths in points are
    /// ten times the numbers of characters.
    let characterWidth = 10.0

    // MARK: - Scrolled Layout

    @Test func scrolledHorizontalLayout() {
        let layout = resolver.layout(
            scroll: true,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 800, height: 600),
            insets: .zero
        )

        // colCount is always 1 for scroll
        #expect(layout.colCount == 1)
        // available = 800 - 30 * 2 = 740
        #expect(layout.lineLength == 740.0)
    }

    @Test func scrolledVerticalTextUsesHeight() {
        let layout = resolver.layout(
            scroll: true,
            verticalText: true,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 800, height: 600),
            insets: .zero
        )

        #expect(layout.colCount == 1)
        // available = 600 (height) - 30 * 2 = 540
        #expect(layout.lineLength == 540.0)
    }

    @Test func scrolledLayoutClampsMaximalLineLength() {
        let layout = resolver.layout(
            scroll: true,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: 60, // 600
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1000, height: 800),
            insets: .zero
        )

        #expect(layout.colCount == 1)
        // available = 1000 - 60 = 940, clamped to max 600
        #expect(layout.lineLength == 600.0)
    }

    @Test func scrolledLayoutWithSafeAreaInsets() {
        let layout = resolver.layout(
            scroll: true,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0, // 30
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 800, height: 600),
            insets: UIEdgeInsets(top: 10, left: 50, bottom: 10, right: 40)
        )

        #expect(layout.colCount == 1)
        // insets max(50, 40) = 50 > page margins 30 -> margins = 50
        // available = 800 - 50 * 2 = 700
        #expect(layout.lineLength == 700.0)
    }

    @Test func scrolledVerticalTextWithInsets() {
        let layout = resolver.layout(
            scroll: true,
            verticalText: true,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0, // 30
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 800, height: 600),
            insets: UIEdgeInsets(top: 50, left: 100, bottom: 40, right: 100)
        )

        #expect(layout.colCount == 1)
        // insets max(50, 40) = 50 > page margins 30 -> margins = 50, the left
        // and right insets are ignored
        // available = 600 (height) - 50 * 2 = 500
        #expect(layout.lineLength == 500.0)
    }

    // MARK: - Paginated Layout Auto

    @Test func paginatedAutoSingleColumnOnPhone() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 390, height: 844),
            insets: .zero
        )

        #expect(layout.colCount == 1)
        // minMarginWidth = 30 * 2 * 1 = 60
        // lineLength = (390 - 60) / 1 = 330
        #expect(layout.lineLength == 330.0)
    }

    @Test func paginatedAutoTwoColumnsOnWideScreen() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1400, height: 900),
            insets: .zero
        )

        #expect(layout.colCount == 2)
        // minMarginWidth = 30 * 2 * 2 = 120
        // lineLength = (1400 - 120) / 2 = 640
        #expect(layout.lineLength == 640.0)
    }

    @Test func paginatedAutoClampsToMaximalLineLength() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: nil,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: 60, // 600
            pageMargins: 1.0,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1400, height: 900),
            insets: .zero
        )

        #expect(layout.colCount == 2)
        // available = (1400 - 120) / 2 = 640, clamped to max 600
        #expect(layout.lineLength == 600.0)
    }

    // MARK: - Paginated Layout N Columns

    @Test func paginatedRequestedColumnsHonoredWhenFitting() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: 2,
            optimalLineLength: 64, // 640
            minimalLineLength: 44, // 440
            maximalLineLength: .infinity,
            pageMargins: 1.0, // 30
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1200, height: 800),
            insets: .zero
        )

        #expect(layout.colCount == 2)
        // available = 1200 - 30 * 2 * 2 = 1080
        // lineLength = 1080 / 2 = 540 >= minimalLineLength 440
        #expect(layout.lineLength == 540.0)
    }

    @Test func paginatedRequestedColumnsReducedWhenBelowMinimalLineLength() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: 2,
            optimalLineLength: 64, // 640
            minimalLineLength: 44, // 440
            maximalLineLength: .infinity,
            pageMargins: 1.0, // 30
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 600, height: 800),
            insets: .zero
        )

        // For 2 columns: available = 600 - 120 = 480 / 2 = 240 < 440
        // Reduces to 1 column: available = 600 - 60 = 540
        #expect(layout.colCount == 1)
        #expect(layout.lineLength == 540.0)
    }

    @Test func paginatedRequestedColumnsClampedToMaximalLineLength() {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: 3,
            optimalLineLength: 64, // 640
            minimalLineLength: 44, // 440
            maximalLineLength: 52, // 520
            pageMargins: 1.0, // 30
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 2000, height: 800),
            insets: .zero
        )

        // available = (2000 - 30 * 2 * 3) / 3 = 606.67 >= 440, clamped to
        // the maximal line length 520, still 3 columns
        #expect(layout == LayoutResolver.Layout(colCount: 3, lineLength: 520))
    }

    /// Requested columns laid out with a minimal line length of `0`.
    struct ZeroMinimalLineLength: Sendable, CustomTestStringConvertible {
        let name: String
        let columnCount: Int
        let width: Double
        var pageMargins: Double = 1.0 // 30
        let expected: LayoutResolver.Layout

        var testDescription: String {
            name
        }
    }

    @Test("a minimal line length of 0 lays out the requested columns, unless the margins leave no room for the lines", arguments: [
        // (951 - 30 * 2 * 3) / 3 = 257
        ZeroMinimalLineLength(name: "short lines", columnCount: 3, width: 951, expected: .init(colCount: 3, lineLength: 257)),
        // (2000 - 30 * 2 * 2) / 2 = 940, capped at 740
        ZeroMinimalLineLength(name: "lines longer than the maximal line length", columnCount: 2, width: 2000, expected: .init(colCount: 2, lineLength: 740)),
        // 390 / 3 = 130 and 390 / 2 = 195 are narrower than the margins
        // 120 * 2, one column of 390 - 120 * 2 = 150 remains
        ZeroMinimalLineLength(name: "margins leaving no room for the lines", columnCount: 3, width: 390, pageMargins: 4.0, expected: .init(colCount: 1, lineLength: 150)),
    ])
    func paginatedRequestedColumnsWithZeroMinimalLineLength(_ example: ZeroMinimalLineLength) {
        let layout = resolver.layout(
            scroll: false,
            verticalText: false,
            columnCount: example.columnCount,
            optimalLineLength: 64, // 640
            minimalLineLength: 0,
            maximalLineLength: 74, // 740
            pageMargins: example.pageMargins,
            characterWidth: characterWidth,
            viewportSize: CGSize(width: example.width, height: 800)
        )

        #expect(layout == example.expected)
    }

    // MARK: - Zero Viewport

    /// A zero viewport, for example before the first layout of the view,
    /// gives empty lines instead of a crash or NaN.
    struct ZeroViewport: Sendable, CustomTestStringConvertible {
        let name: String
        var scroll: Bool = false
        var columnCount: Int?
        let expected: LayoutResolver.Layout

        var testDescription: String {
            name
        }
    }

    @Test("a zero viewport gives empty lines", arguments: [
        ZeroViewport(name: "scrolled", scroll: true, expected: .init(colCount: 1, lineLength: 0)),
        ZeroViewport(name: "automatic columns", expected: .init(colCount: 1, lineLength: 0)),
        // The margins leave no room for the lines of two columns.
        ZeroViewport(name: "two requested columns", columnCount: 2, expected: .init(colCount: 1, lineLength: 0)),
    ])
    func zeroViewport(_ test: ZeroViewport) {
        for verticalText in [false, true] {
            let layout = resolver.layout(
                scroll: test.scroll,
                verticalText: verticalText,
                columnCount: test.columnCount,
                optimalLineLength: 64, // 640
                minimalLineLength: 44, // 440
                maximalLineLength: 74, // 740
                pageMargins: 1.0,
                characterWidth: characterWidth,
                viewportSize: .zero,
                insets: UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
            )

            #expect(layout == test.expected, "verticalText: \(verticalText)")
        }
    }

    // MARK: - EPUBSettings Overload

    @Test func layoutWithEPUBSettings() {
        let layout = resolver.layout(
            settings: settings(),
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1400, height: 900)
        )

        #expect(layout.colCount == 2)
        #expect(layout.lineLength == 640.0)
    }

    @Test func layoutWithEPUBSettingsUsesOptimalLineLengthAndPageMargins() {
        let layout = resolver.layout(
            settings: settings(optimalLineLength: 32, pageMargins: 2.0),
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 1400, height: 900)
        )

        // optimal: 32 * 10 = 320, margins: 30 * 2 = 60
        // floating colCount: (1400 - 381.8) / 320 = 3.2 -> 3
        // lineLength = (1400 - 60 * 2 * 3) / 3 = 346.67
        expectLayout(layout, .init(colCount: 3, lineLength: (1400 - 60 * 2 * 3) / 3))
    }

    @Test func layoutWithEPUBSettingsUsesMinimalAndMaximalLineLengths() {
        let layout = resolver.layout(
            settings: settings(
                columnCount: 2,
                maximalLineLength: 74, // 740
                minimalLineLength: 44 // 440
            ),
            characterWidth: characterWidth,
            viewportSize: CGSize(width: 900, height: 600)
        )

        // 2 columns: (900 - 120) / 2 = 390 < 440, falls back to 1 column
        // 1 column: 900 - 60 = 840, clamped to the maximal line length 740
        #expect(layout.colCount == 1)
        #expect(layout.lineLength == 740.0)
    }

    // MARK: - Default Line Lengths

    /// Layout with the default line lengths and settings, on the screens of
    /// the devices in points, with the width of a character at a 100% font
    /// size.
    struct DeviceLayout: Sendable, CustomTestStringConvertible {
        let name: String
        let width: Double
        var safeArea: Double = 0
        var scroll: Bool = false
        var userInterfaceIdiom: UIUserInterfaceIdiom = .pad
        let colCount: Int
        let lineLength: Double

        var testDescription: String {
            scroll ? "\(name), scrolled" : name
        }
    }

    @Test("layout with the default settings", arguments: [
        // Two columns of the optimal line length need 2 × (40 × 8.89 + 2 × 30)
        // = 831.38pt, three columns 1247.08pt, and the maximal line length is
        // 70 × 8.89 = 622.46.
        DeviceLayout(name: "below the 2 columns threshold", width: 831, colCount: 1, lineLength: 70 * iowanWidth),
        DeviceLayout(name: "at the 2 columns threshold", width: 832, colCount: 2, lineLength: 356),
        // The optimal line length is 30 characters on iPhone.
        DeviceLayout(name: "iPhone 17 Pro portrait", width: 402, userInterfaceIdiom: .phone, colCount: 1, lineLength: 342),
        DeviceLayout(name: "iPhone 17 Pro landscape", width: 874, safeArea: 62, userInterfaceIdiom: .phone, colCount: 2, lineLength: 313),
        DeviceLayout(name: "iPhone Duo unfolded landscape", width: 951, safeArea: 84, userInterfaceIdiom: .phone, colCount: 2, lineLength: 307.5),
        DeviceLayout(name: "iPad mini portrait", width: 744, colCount: 1, lineLength: 70 * iowanWidth),
        DeviceLayout(name: "iPad mini landscape", width: 1133, colCount: 2, lineLength: 506.5),
        DeviceLayout(name: "iPad Air 11-inch portrait", width: 820, colCount: 1, lineLength: 70 * iowanWidth),
        DeviceLayout(name: "iPad Air 11-inch landscape", width: 1180, colCount: 2, lineLength: 530),
        DeviceLayout(name: "iPad Pro 11-inch landscape", width: 1210, colCount: 2, lineLength: 545),
        DeviceLayout(name: "iPad Air 13-inch landscape", width: 1366, colCount: 3, lineLength: 1366.0 / 3 - 60),
        DeviceLayout(name: "iPad Pro 13-inch portrait", width: 1032, colCount: 2, lineLength: 456),
        DeviceLayout(name: "iPad Pro 13-inch landscape", width: 1376, colCount: 3, lineLength: 1376.0 / 3 - 60),
        DeviceLayout(name: "iPhone 17 Pro portrait", width: 402, scroll: true, userInterfaceIdiom: .phone, colCount: 1, lineLength: 342),
        DeviceLayout(name: "iPhone 17 Pro landscape", width: 874, safeArea: 62, scroll: true, userInterfaceIdiom: .phone, colCount: 1, lineLength: 70 * iowanWidth),
        DeviceLayout(name: "iPad Air 11-inch landscape", width: 1180, scroll: true, colCount: 1, lineLength: 70 * iowanWidth),
        DeviceLayout(name: "iPad Pro 13-inch landscape", width: 1376, scroll: true, colCount: 1, lineLength: 70 * iowanWidth),
    ])
    func defaultLayout(device: DeviceLayout) {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(scroll: device.scroll), userInterfaceIdiom: device.userInterfaceIdiom),
            characterWidth: iowanWidth,
            viewportSize: CGSize(width: device.width, height: 800),
            insets: UIEdgeInsets(top: 0, left: device.safeArea, bottom: 0, right: device.safeArea)
        )

        #expect(layout == LayoutResolver.Layout(colCount: device.colCount, lineLength: device.lineLength))
    }

    @Test("the default maximal line length limits the height of the vertical lines")
    func defaultLayoutWithVerticalText() {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(verticalText: true)),
            characterWidth: iowanWidth,
            viewportSize: CGSize(width: 820, height: 1180)
        )

        #expect(layout == LayoutResolver.Layout(colCount: 1, lineLength: 70 * iowanWidth))
    }

    @Test("the lines take all the available width with an infinite maximal line length", arguments: [false, true])
    func layoutWithInfiniteMaximalLineLength(scroll: Bool) {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(maximalLineLength: .infinity, scroll: scroll)),
            characterWidth: iowanWidth,
            viewportSize: CGSize(width: 800, height: 800)
        )

        // 800 - 2 × 30
        #expect(layout == LayoutResolver.Layout(colCount: 1, lineLength: 740))
    }

    private func defaultSettings(
        preferences: EPUBPreferences = EPUBPreferences(),
        defaults: EPUBDefaults = EPUBDefaults(),
        userInterfaceIdiom: UIUserInterfaceIdiom = .pad
    ) -> EPUBSettings {
        EPUBSettings(
            preferences: preferences,
            defaults: defaults,
            metadata: Metadata(title: "Test"),
            userInterfaceIdiom: userInterfaceIdiom
        )
    }

    private func settings(
        columnCount: Int? = nil,
        maximalLineLength: Double = .infinity,
        minimalLineLength: Double = 0,
        optimalLineLength: Double = 64, // 640
        pageMargins: Double = 1.0
    ) -> EPUBSettings {
        EPUBSettings(
            backgroundColor: nil,
            blendImages: false,
            columnCount: columnCount,
            darkenImages: nil,
            fit: .auto,
            fontFamily: nil,
            fontSize: 1.0,
            fontWeight: nil,
            fontWidth: nil,
            hyphens: nil,
            invertGaiji: false,
            invertImages: false,
            language: nil,
            letterSpacing: nil,
            ligatures: nil,
            lineHeight: nil,
            linkColor: nil,
            maximalLineLength: maximalLineLength,
            minimalLineLength: minimalLineLength,
            noRuby: false,
            offsetFirstPage: nil,
            optimalLineLength: optimalLineLength,
            pageMargins: pageMargins,
            paragraphIndent: nil,
            paragraphSpacing: nil,
            readingProgression: .ltr,
            scroll: false,
            spread: .auto,
            textAlign: nil,
            textColor: nil,
            textNormalization: false,
            verticalText: false,
            visitedColor: nil,
            wordSpacing: nil
        )
    }

    // MARK: - Character Width

    /// Layout with the default settings, with the width of a character at
    /// another font size than 100%.
    struct CharacterWidthLayout: Sendable, CustomTestStringConvertible {
        let name: String
        let characterWidth: Double
        let width: Double
        var scroll: Bool = false
        let colCount: Int
        let lineLength: Double

        var testDescription: String {
            scroll ? "\(name), scrolled" : name
        }
    }

    @Test("the line lengths follow the width of a character, but not the margins", arguments: [
        // Two columns of the optimal line length need 2 × (40 × 8.89 × scale
        // + 2 × 30). At 80%: 689.11pt.
        CharacterWidthLayout(name: "80%, below the 2 columns threshold", characterWidth: iowanWidth * 0.8, width: 689, colCount: 1, lineLength: 70 * iowanWidth * 0.8),
        CharacterWidthLayout(name: "80%, above the 2 columns threshold", characterWidth: iowanWidth * 0.8, width: 690, colCount: 2, lineLength: 285),
        // At 120%: 973.66pt.
        CharacterWidthLayout(name: "120%, below the 2 columns threshold", characterWidth: iowanWidth * 1.2, width: 973, colCount: 1, lineLength: 70 * iowanWidth * 1.2),
        CharacterWidthLayout(name: "120%, above the 2 columns threshold", characterWidth: iowanWidth * 1.2, width: 974, colCount: 2, lineLength: 427),
        // The margins stay 30pt.
        CharacterWidthLayout(name: "150%, iPhone 17 Pro portrait", characterWidth: iowanWidth * 1.5, width: 402, colCount: 1, lineLength: 342),
        CharacterWidthLayout(name: "200%, iPad mini landscape", characterWidth: iowanWidth * 2, width: 1133, colCount: 1, lineLength: 1073),
        CharacterWidthLayout(name: "200%, iPad mini landscape", characterWidth: iowanWidth * 2, width: 1133, scroll: true, colCount: 1, lineLength: 1073),
        // The maximal line length limits the scrolled lines.
        CharacterWidthLayout(name: "150%, iPad Air 13-inch landscape", characterWidth: iowanWidth * 1.5, width: 1366, scroll: true, colCount: 1, lineLength: 70 * iowanWidth * 1.5),
    ])
    func characterWidthLayout(_ test: CharacterWidthLayout) {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(scroll: test.scroll)),
            characterWidth: test.characterWidth,
            viewportSize: CGSize(width: test.width, height: 800)
        )

        expectLayout(layout, .init(colCount: test.colCount, lineLength: test.lineLength))
    }

    /// Two columns of (1000 - 4 × 30) / 2 = 440pt are requested, with the
    /// default minimal line length of 30 characters.
    @Test("the minimal line length of the requested columns follows the width of a character", arguments: [
        // 30 × 8.89 × 1.6 = 426.8pt.
        CharacterWidthLayout(name: "160%", characterWidth: iowanWidth * 1.6, width: 1000, colCount: 2, lineLength: 440),
        // 30 × 8.89 × 1.65 = 440.17pt, one column of 1000 - 2 × 30 = 940pt.
        CharacterWidthLayout(name: "165%", characterWidth: iowanWidth * 1.65, width: 1000, colCount: 1, lineLength: 940),
    ])
    func characterWidthMinimalLineLength(_ test: CharacterWidthLayout) {
        let layout = resolver.layout(
            settings: defaultSettings(
                preferences: EPUBPreferences(columnCount: 2, maximalLineLength: .infinity)
            ),
            characterWidth: test.characterWidth,
            viewportSize: CGSize(width: test.width, height: 800)
        )

        expectLayout(layout, .init(colCount: test.colCount, lineLength: test.lineLength))
    }

    /// One column is requested, with the default maximal line length of 70
    /// characters.
    @Test("the maximal line length of the requested columns follows the width of a character", arguments: [
        CharacterWidthLayout(name: "50%", characterWidth: iowanWidth * 0.5, width: 1366, colCount: 1, lineLength: 70 * iowanWidth * 0.5),
        // 70 × 8.89 × 2.5 = 1556.15pt is longer than 1366 - 2 × 30.
        CharacterWidthLayout(name: "250%", characterWidth: iowanWidth * 2.5, width: 1366, colCount: 1, lineLength: 1306),
    ])
    func characterWidthMaximalLineLength(_ test: CharacterWidthLayout) {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(columnCount: 1)),
            characterWidth: test.characterWidth,
            viewportSize: CGSize(width: test.width, height: 800)
        )

        expectLayout(layout, .init(colCount: test.colCount, lineLength: test.lineLength))
    }

    @Test("the margins don't follow the width of a character", arguments: [false, true])
    func characterWidthDoesNotScaleMargins(scroll: Bool) {
        let layout = resolver.layout(
            scroll: scroll,
            verticalText: false,
            columnCount: 2,
            optimalLineLength: 65,
            minimalLineLength: 0,
            maximalLineLength: .infinity,
            pageMargins: 1.5, // 45
            characterWidth: iowanWidth * 2,
            viewportSize: CGSize(width: 1000, height: 800),
            insets: .zero
        )

        if scroll {
            // 1000 - 2 × 45
            #expect(layout == LayoutResolver.Layout(colCount: 1, lineLength: 910))
        } else {
            // (1000 - 4 × 45) / 2
            #expect(layout == LayoutResolver.Layout(colCount: 2, lineLength: 410))
        }
    }

    @Test("the maximal line length of the vertical lines follows the width of a character")
    func characterWidthWithVerticalText() {
        let layout = resolver.layout(
            settings: defaultSettings(preferences: EPUBPreferences(scroll: true, verticalText: true)),
            characterWidth: iowanWidth * 1.5,
            viewportSize: CGSize(width: 820, height: 1180)
        )

        // 70 × 8.89 × 1.5 = 933.69, below 1180 - 2 × 30
        expectLayout(layout, .init(colCount: 1, lineLength: 70 * iowanWidth * 1.5))
    }

    /// Layout with the default line lengths, with large margins or line
    /// lengths.
    @Suite("With extreme settings") struct Extremes {
        let resolver = LayoutResolver()

        struct ExtremeLayout: Sendable, CustomTestStringConvertible {
            let name: String
            var scroll: Bool = false
            var columnCount: Int?
            var minimalLineLength: Double = 0
            var maximalLineLength: Double = .infinity
            let pageMargins: Double
            var characterWidth: Double = iowanWidth
            let width: Double
            let expected: LayoutResolver.Layout

            var testDescription: String {
                name
            }
        }

        @Test("resolves extreme settings", arguments: [
            // The maximal line length 40 × 8.89 × 0.4 = 142.28 is below the
            // 2 × 120pt margins.
            ExtremeLayout(name: "a maximal line length shorter than the margins, scrolled", scroll: true, maximalLineLength: 40, pageMargins: 4, characterWidth: iowanWidth * 0.4, width: 1000, expected: .init(colCount: 1, lineLength: 40 * iowanWidth * 0.4)),
            ExtremeLayout(name: "a maximal line length shorter than the margins, one requested column", columnCount: 1, maximalLineLength: 40, pageMargins: 4, characterWidth: iowanWidth * 0.4, width: 1000, expected: .init(colCount: 1, lineLength: 40 * iowanWidth * 0.4)),
            // The 120pt margins take each 195pt column, one column remains.
            ExtremeLayout(name: "margins wider than the requested columns", columnCount: 2, pageMargins: 4, width: 390, expected: .init(colCount: 1, lineLength: 150)),
            ExtremeLayout(name: "margins wider than the requested columns, with a minimal line length", columnCount: 2, minimalLineLength: 40, pageMargins: 4, width: 390, expected: .init(colCount: 1, lineLength: 150)),
            ExtremeLayout(name: "margins wider than the viewport, scrolled", scroll: true, pageMargins: 4, width: 200, expected: .init(colCount: 1, lineLength: 0)),
            ExtremeLayout(name: "margins wider than the viewport, auto", pageMargins: 4, width: 200, expected: .init(colCount: 1, lineLength: 0)),
            // Two columns of (600 - 4 × 90) / 2 = 120pt are below the
            // 355.69pt minimal line length, even though three columns have
            // less room.
            ExtremeLayout(name: "the minimal line length of the requested columns is kept when reducing them", columnCount: 3, minimalLineLength: 40, pageMargins: 3, width: 600, expected: .init(colCount: 1, lineLength: 420)),
            // The single column of 600 - 2 × 120 = 360pt is limited by the
            // maximal line length 40 × 8.89 × 0.4 = 142.28.
            ExtremeLayout(name: "the maximal line length of the requested columns is kept when reducing them", columnCount: 3, minimalLineLength: 40, maximalLineLength: 40, pageMargins: 4, characterWidth: iowanWidth * 0.4, width: 600, expected: .init(colCount: 1, lineLength: 40 * iowanWidth * 0.4)),
            ExtremeLayout(name: "an infinite character width keeps the requested columns without minimal line length", columnCount: 2, pageMargins: 1, characterWidth: .infinity, width: 1000, expected: .init(colCount: 2, lineLength: 440)),
            ExtremeLayout(name: "an infinite character width leaves one column with a minimal line length", columnCount: 2, minimalLineLength: 40, pageMargins: 1, characterWidth: .infinity, width: 1000, expected: .init(colCount: 1, lineLength: 940)),
            ExtremeLayout(name: "an infinite character width doesn't limit the scrolled lines", scroll: true, maximalLineLength: 80, pageMargins: 1, characterWidth: .infinity, width: 1000, expected: .init(colCount: 1, lineLength: 940)),
        ])
        func extremeLayout(_ test: ExtremeLayout) {
            let layout = resolver.layout(
                scroll: test.scroll,
                verticalText: false,
                columnCount: test.columnCount,
                optimalLineLength: 65,
                minimalLineLength: test.minimalLineLength,
                maximalLineLength: test.maximalLineLength,
                pageMargins: test.pageMargins,
                characterWidth: test.characterWidth,
                viewportSize: CGSize(width: test.width, height: 800)
            )

            expectLayout(layout, test.expected)
        }

        struct Mode: Sendable, CustomTestStringConvertible {
            let name: String
            var scroll: Bool = false
            var columnCount: Int?

            var testDescription: String {
                name
            }
        }

        @Test("the lines fit in the viewport, and are only empty in a single column", arguments: [
            Mode(name: "scrolled", scroll: true),
            Mode(name: "auto"),
            Mode(name: "one requested column", columnCount: 1),
            Mode(name: "two requested columns", columnCount: 2),
            Mode(name: "three requested columns", columnCount: 3),
        ], [1.0, 100, 390, 2000])
        func linesFitInViewport(mode: Mode, width: Double) {
            // The bounds of the preferences editor, and safe area insets
            // larger than the margins. The viewport is square, so the lines
            // have the same room with vertical text.
            for verticalText in [false, true] {
                for pageMargins in [0.0, 4.0] {
                    // An infinite width comes from an infinite letter spacing
                    // or font size.
                    for characterWidth in [iowanWidth * 0.1, iowanWidth * 5, .infinity] {
                        for lineLength in [nil, 30.0, 130.0] {
                            for inset in [0.0, 300.0] {
                                let layout = resolver.layout(
                                    scroll: mode.scroll,
                                    verticalText: verticalText,
                                    columnCount: mode.columnCount,
                                    optimalLineLength: lineLength ?? 65,
                                    minimalLineLength: lineLength ?? 0,
                                    maximalLineLength: lineLength ?? .infinity,
                                    pageMargins: pageMargins,
                                    characterWidth: characterWidth,
                                    viewportSize: CGSize(width: width, height: width),
                                    insets: UIEdgeInsets(top: inset, left: inset, bottom: inset, right: inset)
                                )

                                let context: Comment = "verticalText: \(verticalText), pageMargins: \(pageMargins), characterWidth: \(characterWidth), lineLength: \(String(describing: lineLength)), inset: \(inset)"
                                #expect(layout.colCount >= 1, context)
                                #expect(layout.lineLength >= 0, context)
                                #expect(layout.colCount == 1 || layout.lineLength > 0, context)
                                #expect(layout.lineLength * Double(layout.colCount) <= width + 0.0001, context)
                            }
                        }
                    }
                }
            }
        }
    }
}
