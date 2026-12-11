//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreText
@testable import ReadiumNavigator
import ReadiumShared
import Testing
import UIKit

struct CharacterWidthResolverTests {
    @Suite("The width of a 0") struct ZeroWidth {
        @Test("in Iowan Old Style at 16pt matches the 578pt of 65 characters")
        func iowanOldStyle() {
            #expect(abs(width(.iowanOldStyle) - 578 / 65) < 0.01)
        }

        @Test("follows the font size")
        func fontSize() {
            #expect(width(.iowanOldStyle, fontSize: 1.5) == width(.iowanOldStyle) * 1.5)
        }

        /// A face of an installed family, measured directly with CoreText.
        struct MatchedFace: Sendable, CustomTestStringConvertible {
            let name: String
            let family: FontFamily
            var fontWeight: Double?
            var fontWidth: Double?
            /// PostScript name of the expected face.
            let face: String

            var testDescription: String {
                name
            }
        }

        @Test("is measured in the face of an installed family matching the weight and width", arguments: [
            // Depends on the faces of Iowan Old Style on iOS: Roman, Bold and
            // their italics, without the Titling or Black faces of macOS.
            MatchedFace(name: "the default face", family: .iowanOldStyle, face: "IowanOldStyle-Roman"),
            MatchedFace(name: "600 without a semibold face", family: .iowanOldStyle, fontWeight: 1.5, face: "IowanOldStyle-Bold"),
            MatchedFace(name: "a condensed face", family: .helveticaNeue, fontWidth: 0.8, face: "HelveticaNeue-CondensedBold"),
        ])
        func matchedFace(_ example: MatchedFace) {
            let measured = width(example.family, fontWeight: example.fontWeight, fontWidth: example.fontWidth)
            #expect(measured == zeroWidth(inFace: example.face))
        }

        @Test("follows the weight axis of a variable font")
        func weightAxis() {
            #expect(width("system-ui", fontWeight: 1.75) == zeroWidth(in: UIFont.systemFont(ofSize: 16, weight: .bold)))
        }

        @Test("follows the width axis of a variable font", arguments: [0.75, 1.25])
        func widthAxis(fontWidth: Double) throws {
            let expected = zeroWidth(inSystemFontWithWdth: fontWidth * 100)
            // Otherwise the default width alone would pass the test.
            try #require(expected != width("system-ui"))
            #expect(width("system-ui", fontWidth: fontWidth) == expected)
        }

        @Test("follows the optical size of a variable font")
        func opticalSize() throws {
            let systemFontAt32 = zeroWidth(in: UIFont.systemFont(ofSize: 32))
            // Otherwise the font size alone would pass the test.
            try #require(systemFontAt32 != 2 * zeroWidth(in: UIFont.systemFont(ofSize: 16)))
            #expect(width("system-ui", fontSize: 2) == systemFontAt32)
        }

        @Test("ignores a NaN weight or width", arguments: [(.nan, nil), (nil, .nan)] as [(Double?, Double?)])
        func invalidValue(fontWeight: Double?, fontWidth: Double?) {
            #expect(width("system-ui", fontWeight: fontWeight, fontWidth: fontWidth) == width("system-ui"))
        }

        @Test("is the constant width of Iowan Old Style with an invalid font size, with or without zoom", arguments: [0, -1, .nan, .infinity])
        func invalidFontSize(fontSize: Double) {
            let expected = 578 / 65 * fontSize
            for bodyZoom in [1, 0.5] {
                let measured = width(.iowanOldStyle, fontSize: fontSize, bodyZoom: bodyZoom)
                #expect(measured == expected || (measured.isNaN && expected.isNaN))
            }
        }
    }

    @Suite("The font stack") struct FontStack {
        @Test("resolves to its first installed family, with the alternates of the declarations")
        func firstInstalledFamily() {
            let declaration = makeDeclaration(fontFamily: "Literata", alternates: ["Unknown", .palatino, .iowanOldStyle])
            #expect(width("Literata", declarations: [declaration]) == width(.palatino))
        }

        /// A family of the stack, resolved like another one.
        struct Family: Sendable, CustomTestStringConvertible {
            let family: FontFamily
            let resolvedAs: FontFamily

            var testDescription: String {
                family.rawValue
            }
        }

        @Test("resolves the generic families to the fonts rendered by WebKit on iOS (Papyrus for fantasy, whose font is unknown), and the names in any case", arguments: [
            Family(family: .serif, resolvedAs: "Times New Roman"),
            Family(family: .sansSerif, resolvedAs: "Helvetica"),
            Family(family: .monospace, resolvedAs: "Menlo"),
            Family(family: .cursive, resolvedAs: "Snell Roundhand"),
            Family(family: .fantasy, resolvedAs: "Papyrus"),
            Family(family: "-apple-system", resolvedAs: "system-ui"),
            Family(family: "ui-sans-serif", resolvedAs: "system-ui"),
            Family(family: "SERIF", resolvedAs: .serif),
            Family(family: "avenir next condensed", resolvedAs: "Avenir Next Condensed"),
        ])
        func family(_ example: Family) {
            #expect(width(example.family) == width(example.resolvedAs))
        }

        /// A system font design.
        struct SystemDesign: Sendable, CustomTestStringConvertible {
            let family: FontFamily
            let design: UIFontDescriptor.SystemDesign

            var testDescription: String {
                family.rawValue
            }
        }

        @Test("resolves the system font designs", arguments: [
            SystemDesign(family: "system-ui", design: .default),
            SystemDesign(family: "ui-serif", design: .serif),
            SystemDesign(family: "ui-monospace", design: .monospaced),
            SystemDesign(family: "ui-rounded", design: .rounded),
        ])
        func systemDesign(_ example: SystemDesign) {
            let descriptor = UIFont.systemFont(ofSize: 16).fontDescriptor.withDesign(example.design)!
            #expect(width(example.family) == zeroWidth(in: UIFont(descriptor: descriptor, size: 16)))
        }
    }

    /// The fixture fonts are declared as Bookish, while their family name is
    /// Literata Fixture or Open Sans Fixture.
    @Suite("A family declared by the app") struct DeclaredFamily {
        @Test("hides an installed family with the same name")
        func installedFamily() throws {
            try #require(zeroWidth(inFontFile: "LiterataFixture-Regular.ttf") != width(.georgia))

            let declaration = makeDeclaration(fontFace("LiterataFixture-Regular.ttf"), fontFamily: .georgia)
            #expect(width(.georgia, declarations: [declaration]) == zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"))
        }

        @Test("without font files is looked up in the installed fonts")
        func withoutFontFiles() {
            let declaration = makeDeclaration(fontFamily: .georgia, alternates: [.palatino])
            #expect(width(.georgia, declarations: [declaration]) == width(.georgia))
        }

        @Test("is measured when it is an alternate of another declaration")
        func alternate() {
            let declarations = [
                makeDeclaration(fontFamily: "First", alternates: ["Bookish"]),
                makeDeclaration(literataFaces),
            ]
            #expect(width("First", declarations: declarations) == zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"))
        }

        @Test("is found whatever the case of its name", arguments: ["bookish", "BOOKISH"] as [FontFamily])
        func caseInsensitive(fontFamily: FontFamily) {
            #expect(width(fontFamily, declarations: [makeDeclaration(literataFaces)]) == zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"))
        }

        /// Several declarations of the family matched with a requested
        /// weight.
        struct Declarations: Sendable, CustomTestStringConvertible {
            let name: String
            let declarations: [AnyHTMLFontFamilyDeclaration]
            var fontWeight: Double?
            /// File of the expected face.
            let file: String

            var testDescription: String {
                name
            }
        }

        @Test("combines the faces of every declaration with its name, in order", arguments: [
            Declarations(name: "the regular face of the first declaration", declarations: splitLiterata, file: "LiterataFixture-Regular.ttf"),
            Declarations(name: "the bold face of the second declaration", declarations: splitLiterata, fontWeight: 1.75, file: "LiterataFixture-Bold.ttf"),
            Declarations(name: "the names in any case", declarations: [
                makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: .normal)),
                makeDeclaration(fontFace("LiterataFixture-Bold.ttf", weight: .bold), fontFamily: "BOOKISH"),
            ], fontWeight: 1.75, file: "LiterataFixture-Bold.ttf"),
            Declarations(name: "a later declaration wins an equal match", declarations: [
                makeDeclaration(fontFace("LiterataFixture-Regular.ttf")),
                makeDeclaration(fontFace("LiterataFixture-Bold.ttf")),
            ], file: "LiterataFixture-Bold.ttf"),
            Declarations(name: "an earlier declaration when the later one can't be read", declarations: [
                makeDeclaration(fontFace("LiterataFixture-Regular.ttf")),
                makeDeclaration(fontFace("Missing.ttf")),
            ], file: "LiterataFixture-Regular.ttf"),
            Declarations(name: "a declaration without font files", declarations: [
                makeDeclaration(alternates: [.georgia]),
                makeDeclaration(fontFace("LiterataFixture-Regular.ttf")),
            ], file: "LiterataFixture-Regular.ttf"),
            Declarations(name: "the bold face of another declaration", declarations: [
                makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: .normal)),
                filesDeclaration("LiterataFixture-Bold.ttf"),
            ], fontWeight: 1.75, file: "LiterataFixture-Bold.ttf"),
            Declarations(name: "a later rule wins an equal match with the face of another declaration", declarations: [
                filesDeclaration("LiterataFixture-Regular.ttf"),
                makeDeclaration(fontFace("LiterataFixture-Bold.ttf", weight: .normal)),
            ], file: "LiterataFixture-Bold.ttf"),
        ])
        func declarations(_ example: Declarations) {
            #expect(width("Bookish", fontWeight: example.fontWeight, declarations: example.declarations) == zeroWidth(inFontFile: example.file))
        }

        /// Faces of a `CSSFontFamilyDeclaration` matched with a requested
        /// weight.
        struct CSSFace: Sendable, CustomTestStringConvertible {
            let name: String
            var fontFaces = literataFaces
            var fontWeight: Double?
            /// File of the expected face.
            let file: String

            var testDescription: String {
                name
            }
        }

        @Test("matches the weight and style of the @font-face rules, whatever the files", arguments: [
            CSSFace(name: "the normal weight", file: "LiterataFixture-Regular.ttf"),
            CSSFace(name: "700", fontWeight: 1.75, file: "LiterataFixture-Bold.ttf"),
            CSSFace(name: "the weight of the rule over the file", fontFaces: [
                fontFace("LiterataFixture-Regular.ttf", weight: .bold),
                fontFace("LiterataFixture-Bold.ttf", weight: .normal),
            ], fontWeight: 1.75, file: "LiterataFixture-Regular.ttf"),
            CSSFace(name: "the style of the rule over the file", fontFaces: [
                fontFace("LiterataFixture-Regular.ttf", style: .italic),
                fontFace("LiterataFixture-Italic.ttf", style: .normal),
            ], file: "LiterataFixture-Italic.ttf"),
            CSSFace(name: "a rule without descriptors is normal", fontFaces: [
                fontFace("LiterataFixture-Bold.ttf"),
                fontFace("LiterataFixture-Regular.ttf", weight: .bold),
            ], file: "LiterataFixture-Bold.ttf"),
            CSSFace(name: "the last of equally close rules wins", fontFaces: [
                fontFace("LiterataFixture-Regular.ttf"),
                fontFace("LiterataFixture-Bold.ttf"),
            ], file: "LiterataFixture-Bold.ttf"),
            CSSFace(name: "the first source which can be read", fontFaces: [
                fontFace("Missing.ttf")
                    .addingSource(file: fontFixtures.url(for: "LiterataFixture-Regular.ttf"))
                    .addingSource(file: fontFixtures.url(for: "LiterataFixture-Bold.ttf")),
            ], file: "LiterataFixture-Regular.ttf"),
            // At 400, the rule of 300 is closer than the one of 700.
            CSSFace(name: "the next closest rule when no source of the closest one can be read", fontFaces: [
                fontFace("LiterataFixture-Regular.ttf", weight: .light),
                fontFace("LiterataFixture-Bold.ttf", weight: .bold),
                fontFace("Missing.ttf", weight: .normal)
                    .addingSource(file: fontFixtures.url(for: "NotAFont.ttf")),
            ], file: "LiterataFixture-Regular.ttf"),
        ])
        func cssFace(_ example: CSSFace) {
            #expect(width("Bookish", fontWeight: example.fontWeight, declarations: [makeDeclaration(example.fontFaces)]) == zeroWidth(inFontFile: example.file))
        }

        @Test("keeps the @font-face rules of a declaration type-erased twice")
        func typeErasedTwice() {
            let declaration = makeDeclaration(
                fontFace("LiterataFixture-Regular.ttf", weight: .bold),
                fontFace("LiterataFixture-Bold.ttf", weight: .normal)
            ).eraseToAnyHTMLFontFamilyDeclaration()
            #expect(width("Bookish", fontWeight: 1.75, declarations: [declaration]) == zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"))
        }

        /// Faces of another declaration matched with a requested weight.
        struct FileFace: Sendable, CustomTestStringConvertible {
            let name: String
            var fontWeight: Double?
            /// File of the expected face.
            let file: String

            var testDescription: String {
                name
            }
        }

        @Test("matches the weight and style of the files with other declarations", arguments: [
            FileFace(name: "the normal weight, without the italic face", file: "LiterataFixture-Regular.ttf"),
            FileFace(name: "700", fontWeight: 1.75, file: "LiterataFixture-Bold.ttf"),
        ])
        func fileFace(_ example: FileFace) {
            let declaration = filesDeclaration("LiterataFixture-Italic.ttf", "LiterataFixture-Bold.ttf", "LiterataFixture-Regular.ttf")
            #expect(width("Bookish", fontWeight: example.fontWeight, declarations: [declaration]) == zeroWidth(inFontFile: example.file))
        }

        @Test("the variable font fixture has a weight and a width axis")
        func variableFontAxes() {
            let defaultWidth = zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf")
            #expect(zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: 300) != defaultWidth)
            #expect(zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: 800) != defaultWidth)
            #expect(zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wdth: 75) != defaultWidth)
        }

        /// A variable font measured with a requested weight and width.
        struct VariableFont: Sendable, CustomTestStringConvertible {
            let name: String
            let declaration: AnyHTMLFontFamilyDeclaration
            var fontWeight: Double?
            var fontWidth: Double?
            /// Expected value of the `wght` axis.
            var wght: Double = 400
            /// Expected value of the `wdth` axis.
            var wdth: Double = 100

            var testDescription: String {
                name
            }
        }

        @Test("follows the axes of a variable font, within the weights of its @font-face rule", arguments: [
            VariableFont(name: "a weight in the range of the rule", declaration: openSans(weight: .variable(300 ... 800)), fontWeight: 2, wght: 800),
            VariableFont(name: "a weight out of the range of the rule", declaration: openSans(weight: .variable(300 ... 600)), fontWeight: 2, wght: 600),
            // The `0` of Open Sans Fixture is as wide from 400 to 700.
            VariableFont(name: "a standard weight", declaration: openSans(weight: .standard(.normal)), fontWeight: 0.75, wght: 400),
            VariableFont(name: "a rule without weight", declaration: openSans(weight: nil), fontWeight: 2, wght: 800),
            VariableFont(name: "a width", declaration: openSans(weight: nil), fontWidth: 0.75, wdth: 75),
            VariableFont(name: "another declaration", declaration: filesDeclaration("OpenSansFixture-Variable.ttf"), fontWeight: 2, fontWidth: 0.75, wght: 800, wdth: 75),
        ])
        func variableFont(_ example: VariableFont) {
            let measured = width("Bookish", fontWeight: example.fontWeight, fontWidth: example.fontWidth, declarations: [example.declaration])
            #expect(measured == zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: example.wght, wdth: example.wdth))
        }

        @Test("is measured in WOFF and WOFF2 files", arguments: ["woff", "woff2"])
        func woff(format: String) {
            let declaration = makeDeclaration(fontFace("LiterataFixture-Regular.\(format)"))
            #expect(width("Bookish", declarations: [declaration]) == zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"))
        }

        /// A declaration whose files can't be read.
        struct Unreadable: Sendable, CustomTestStringConvertible {
            let name: String
            let declaration: AnyHTMLFontFamilyDeclaration
            /// Family the font is measured in.
            var measuredIn: FontFamily = .palatino

            var testDescription: String {
                name
            }
        }

        @Test("falls back on its alternates, then Times, when its files can't be read", arguments: [
            Unreadable(name: "a missing file", declaration: makeDeclaration(fontFace("Missing.ttf"), alternates: [.palatino])),
            Unreadable(name: "a file which is not a font", declaration: makeDeclaration(fontFace("NotAFont.ttf"), alternates: [.palatino])),
            Unreadable(name: "no alternates", declaration: makeDeclaration(fontFace("Missing.ttf")), measuredIn: "Times New Roman"),
            Unreadable(name: "another declaration", declaration: filesDeclaration("Missing.ttf", "NotAFont.ttf", alternates: [.palatino])),
        ])
        func unreadable(_ example: Unreadable) {
            #expect(width("Bookish", declarations: [example.declaration]) == width(example.measuredIn))
        }
    }

    /// A font measured in another family.
    struct Fallback: Sendable, CustomTestStringConvertible {
        let name: String
        let family: FontFamily?
        let measuredIn: FontFamily

        var testDescription: String {
            name
        }
    }

    /// The last resort, a constant width, is not tested as Iowan Old Style is
    /// always installed on iOS.
    @Test("a font which can't be measured falls back on another family, with the requested weight", arguments: [
        Fallback(name: "the publisher's fonts in Iowan Old Style", family: nil, measuredIn: .iowanOldStyle),
        // The standard font of WebKit.
        Fallback(name: "an unknown family in Times", family: "Unknown", measuredIn: "Times New Roman"),
    ])
    func fallback(_ example: Fallback) {
        #expect(width(example.family) == width(example.measuredIn))
        #expect(width(example.family, fontWeight: 1.75) == width(example.measuredIn, fontWeight: 1.75))
    }

    /// A face measured at a weight of 600 or more.
    struct SyntheticBold: Sendable, CustomTestStringConvertible {
        let name: String
        var family: FontFamily = "Bookish"
        var declaration: AnyHTMLFontFamilyDeclaration?
        var fontWeight: Double = 1.75
        /// Width of the `0` glyph of the face, at 16pt, without synthetic
        /// bold.
        let glyphWidth: Double
        let isEmboldened: Bool

        var testDescription: String {
            name
        }
    }

    @Test("a face lighter than 600 is emboldened by 1/36em at a weight of 600 or more, like in WebKit", arguments: [
        SyntheticBold(name: "a declared face at 600", declaration: literata(weight: .normal), fontWeight: 1.5, glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"), isEmboldened: true),
        SyntheticBold(name: "a declared face at 500", declaration: literata(weight: .normal), fontWeight: 1.25, glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"), isEmboldened: false),
        SyntheticBold(name: "a declared bold face", declaration: literata(weight: .bold), glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"), isEmboldened: false),
        SyntheticBold(name: "a variable font limited below 600", declaration: openSans(weight: .variable(300 ... 500)), glyphWidth: zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: 500), isEmboldened: true),
        SyntheticBold(name: "a variable font limited to 600", declaration: openSans(weight: .variable(300 ... 600)), glyphWidth: zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: 600), isEmboldened: false),
        SyntheticBold(name: "a static font without font-weight", declaration: makeDeclaration(fontFace("LiterataFixture-Regular.ttf")), glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Regular.ttf"), isEmboldened: true),
        SyntheticBold(name: "a static bold font without font-weight", declaration: makeDeclaration(fontFace("LiterataFixture-Bold.ttf")), glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Bold.ttf"), isEmboldened: true),
        SyntheticBold(name: "a variable font reaching 600 without font-weight", declaration: openSans(weight: nil), glyphWidth: zeroWidth(inFontFile: "OpenSansFixture-Variable.ttf", wght: 700), isEmboldened: false),
        SyntheticBold(name: "a static bold font with another declaration", declaration: filesDeclaration("LiterataFixture-Bold.ttf"), glyphWidth: zeroWidth(inFontFile: "LiterataFixture-Bold.ttf"), isEmboldened: false),
        SyntheticBold(name: "an installed family without bold face", family: "Papyrus", glyphWidth: zeroWidth(inFace: "Papyrus"), isEmboldened: true),
        SyntheticBold(name: "an installed bold face", family: .georgia, glyphWidth: zeroWidth(inFace: "Georgia-Bold"), isEmboldened: false),
    ])
    func syntheticBold(_ example: SyntheticBold) {
        let measured = width(example.family, fontWeight: example.fontWeight, declarations: example.declaration.map { [$0] } ?? [])
        #expect(abs(measured - (example.glyphWidth + (example.isEmboldened ? 16 / 36 : 0))) < 0.000001)
    }

    @Suite("With the CJK stylesheets, a character") struct CJK {
        @Test("is 1em wide, whatever the font", arguments: [nil, "Avenir Next Condensed", "Unknown", "Bookish"] as [FontFamily?])
        func oneEm(fontFamily: FontFamily?) {
            #expect(width(fontFamily, fontWeight: 2, fontWidth: 2, fontSize: 1.5, isCJK: true, declarations: [makeDeclaration(literataFaces)]) == 24)
        }
    }

    /// A letter spacing added to the width of a character.
    struct LetterSpacing: Sendable, CustomTestStringConvertible {
        let name: String
        let letterSpacing: Double?
        var bodyZoom: Double = 1
        var isCJK = false
        let spacing: Double

        var testDescription: String {
            name
        }
    }

    @Test("the letter spacing is added to a character, scaled by the zoom on body", arguments: [
        LetterSpacing(name: "no letter spacing", letterSpacing: nil, spacing: 0),
        LetterSpacing(name: "without zoom", letterSpacing: 0.1, spacing: 0.1 * 16),
        LetterSpacing(name: "with a zoom", letterSpacing: 0.1, bodyZoom: 1.5, spacing: 0.1 * 16 * 1.5),
        LetterSpacing(name: "negative", letterSpacing: -0.1, bodyZoom: 1.5, spacing: -0.1 * 16 * 1.5),
        LetterSpacing(name: "NaN", letterSpacing: .nan, spacing: 0),
        LetterSpacing(name: "infinite", letterSpacing: .infinity, spacing: .infinity),
        LetterSpacing(name: "CJK", letterSpacing: 0.1, bodyZoom: 1.5, isCJK: true, spacing: 0.1 * 16 * 1.5),
    ])
    func letterSpacing(_ example: LetterSpacing) {
        let glyph = width(.iowanOldStyle, fontSize: 1.5, isCJK: example.isCJK)
        let measured = width(.iowanOldStyle, fontSize: 1.5, letterSpacing: example.letterSpacing, bodyZoom: example.bodyZoom, isCJK: example.isCJK)
        let expected = glyph + example.spacing
        #expect(measured == expected || abs(measured - expected) < 0.000001)
    }

    /// A small font size, scaled by the zoom on body or not.
    struct MinimumSize: Sendable, CustomTestStringConvertible {
        let name: String
        let fontSize: Double
        let bodyZoom: Double
        var letterSpacing: Double?
        var isCJK = false
        /// Font size the glyph is measured at, as a factor of 16pt.
        let measuredSizeFactor: Double

        var testDescription: String {
            name
        }
    }

    @Test("with a zoom on body, the glyph is not smaller than 9pt, like in WebKit", arguments: [
        MinimumSize(name: "zoomed below 9pt", fontSize: 0.25, bodyZoom: 0.25, measuredSizeFactor: 9 / 16),
        MinimumSize(name: "zoomed to 9pt", fontSize: 0.5625, bodyZoom: 0.5625, measuredSizeFactor: 0.5625),
        MinimumSize(name: "zoomed above 9pt", fontSize: 0.75, bodyZoom: 0.75, measuredSizeFactor: 0.75),
        MinimumSize(name: "without zoom", fontSize: 0.25, bodyZoom: 1, measuredSizeFactor: 0.25),
        MinimumSize(name: "with letter spacing", fontSize: 0.25, bodyZoom: 0.25, letterSpacing: 0.1, measuredSizeFactor: 9 / 16),
        MinimumSize(name: "CJK", fontSize: 0.25, bodyZoom: 0.25, isCJK: true, measuredSizeFactor: 9 / 16),
    ])
    func minimumSize(_ example: MinimumSize) {
        let measured = width(.iowanOldStyle, fontSize: example.fontSize, letterSpacing: example.letterSpacing, bodyZoom: example.bodyZoom, isCJK: example.isCJK)
        let spacing = (example.letterSpacing ?? 0) * 16 * example.bodyZoom
        #expect(abs(measured - (width(.iowanOldStyle, fontSize: example.measuredSizeFactor, isCJK: example.isCJK) + spacing)) < 0.000001)
    }

    @Test("a resolver measuring several fonts returns the width of each one")
    func cache() {
        let declarations = [makeDeclaration(literataFaces)]
        let fonts: [(family: FontFamily?, fontWeight: Double?, fontWidth: Double?, fontSize: Double)] = [
            (.iowanOldStyle, nil, nil, 1),
            (nil, nil, nil, 1),
            (.iowanOldStyle, 1.75, nil, 1),
            (.helveticaNeue, nil, 0.8, 1),
            (.iowanOldStyle, nil, nil, 1.5),
            ("Unknown", nil, nil, 1),
            ("Bookish", nil, nil, 1),
            ("Bookish", 1.75, nil, 1),
        ]
        let shared = CharacterWidthResolver(fontFamilyDeclarations: declarations)
        for _ in 0 ..< 2 {
            for font in fonts {
                let measured = shared.characterWidth(
                    in: CharacterWidthResolver.Font(family: font.family, fontWeight: font.fontWeight, fontWidth: font.fontWidth, fontSize: font.fontSize),
                    letterSpacing: nil,
                    bodyZoom: 1,
                    isCJK: false
                )
                #expect(measured == width(font.family, fontWeight: font.fontWeight, fontWidth: font.fontWidth, fontSize: font.fontSize, declarations: declarations))
            }
        }
    }

    /// Faces matched with a requested weight and width.
    struct Matching: Sendable, CustomTestStringConvertible {
        let name: String
        let faces: [FontFaceAttributes]
        var weight: Double = 400
        var width: Double = 100
        /// Index of the expected face.
        let expected: Int

        var testDescription: String {
            name
        }
    }

    @Test("the face is matched with the CSS font matching algorithm", arguments: [
        Matching(name: "a condensed width prefers the narrower faces", faces: [face(width: 100), face(width: 87.5)], width: 95, expected: 1),
        Matching(name: "an expanded width prefers the wider faces", faces: [face(width: 100), face(width: 112.5)], width: 105, expected: 1),
        Matching(name: "100% prefers the narrower faces", faces: [face(width: 87.5), face(width: 112.5)], width: 100, expected: 0),
        Matching(name: "the width is matched before the weight", faces: [face(400, width: 100), face(700, width: 75)], width: 75, expected: 1),
        Matching(name: "400 prefers the heavier weights up to 500", faces: [face(300), face(500)], weight: 400, expected: 1),
        Matching(name: "450 prefers the lighter weights to the ones above 500", faces: [face(350), face(520)], weight: 450, expected: 0),
        Matching(name: "450 prefers the closest weight above 500 without a lighter one", faces: [face(600), face(700)], weight: 450, expected: 0),
        Matching(name: "500 prefers the lighter weights to the ones above 500", faces: [face(400), face(600)], weight: 500, expected: 0),
        Matching(name: "300 prefers the lighter weights", faces: [face(250), face(320)], weight: 300, expected: 0),
        Matching(name: "300 prefers the closest heavier weight without a lighter one", faces: [face(500), face(700)], weight: 300, expected: 0),
        Matching(name: "600 prefers the heavier weights", faces: [face(550), face(700)], weight: 600, expected: 1),
        Matching(name: "700 prefers the closest lighter weight without a heavier one", faces: [face(300), face(400)], weight: 700, expected: 1),
        Matching(name: "the italic faces are excluded", faces: [face(400, italic: true), face(700)], expected: 1),
        Matching(name: "an italic face is used without an upright one", faces: [face(700, italic: true), face(400, italic: true)], expected: 1),
        Matching(name: "a weight axis covers its range", faces: [face(600), face(100 ... 900)], weight: 650, expected: 1),
        Matching(name: "the closest value of a weight axis is compared", faces: [face(100 ... 300), face(500)], weight: 600, expected: 1),
        Matching(name: "the first of equally close faces is chosen", faces: [face(700), face(700)], expected: 0),
    ])
    func matching(_ example: Matching) {
        let nearest = FontFaceAttributes.nearest(in: Array(example.faces.indices), weight: example.weight, width: example.width) { example.faces[$0] }
        #expect(nearest == example.expected)
    }
}

// MARK: - Helpers

/// Returns the width of a character for `fontFamily`, at a 100% font size by
/// default, measured by a new resolver with the given font family
/// declarations.
private func width(
    _ fontFamily: FontFamily?,
    fontWeight: Double? = nil,
    fontWidth: Double? = nil,
    fontSize: Double = 1,
    letterSpacing: Double? = nil,
    bodyZoom: Double = 1,
    isCJK: Bool = false,
    declarations: [AnyHTMLFontFamilyDeclaration] = []
) -> Double {
    CharacterWidthResolver(fontFamilyDeclarations: declarations).characterWidth(
        in: CharacterWidthResolver.Font(family: fontFamily, fontWeight: fontWeight, fontWidth: fontWidth, fontSize: fontSize),
        letterSpacing: letterSpacing,
        bodyZoom: bodyZoom,
        isCJK: isCJK
    )
}

/// A declaration of Bookish which is not a `CSSFontFamilyDeclaration`, whose
/// faces get the weight and style written in their files.
private struct FilesDeclaration: HTMLFontFamilyDeclaration {
    let fontFamily: FontFamily = "Bookish"
    let alternates: [FontFamily]
    let fontFiles: [FileURL]

    func inject(in html: String, servedFiles: [FileURL: any AbsoluteURL]) throws -> String {
        html
    }
}

/// Returns a `FilesDeclaration` of the given font files of the fixtures.
private func filesDeclaration(_ files: String..., alternates: [FontFamily] = []) -> AnyHTMLFontFamilyDeclaration {
    FilesDeclaration(alternates: alternates, fontFiles: files.map { fontFixtures.url(for: $0) }).eraseToAnyHTMLFontFamilyDeclaration()
}

/// Returns a declaration of Literata Fixture with only its regular file,
/// whose `@font-face` rule has the given weight.
private func literata(weight: CSSStandardFontWeight) -> AnyHTMLFontFamilyDeclaration {
    makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: weight))
}

/// Returns the attributes of a static face.
private func face(_ weight: Double = 400, width: Double = 100, italic: Bool = false) -> FontFaceAttributes {
    FontFaceAttributes(weight: weight ... weight, width: width ... width, isItalic: italic)
}

/// Returns the attributes of a face with a weight axis.
private func face(_ weight: ClosedRange<Double>) -> FontFaceAttributes {
    FontFaceAttributes(weight: weight, width: 100 ... 100, isItalic: false)
}

/// Returns the width of a `0` at 16pt in the face with the given PostScript
/// name.
private func zeroWidth(inFace postScriptName: String) -> Double {
    let font = CTFontCreateWithName(postScriptName as CFString, 16, nil)
    #expect(CTFontCopyPostScriptName(font) as String == postScriptName)
    return zeroWidth(in: font)
}

private func zeroWidth(in font: UIFont) -> Double {
    zeroWidth(in: font as CTFont)
}

/// Returns the width of a `0` at 16pt in the system font, with the given
/// value of its `wdth` axis.
private func zeroWidth(inSystemFontWithWdth wdth: Double) -> Double {
    let descriptor = CTFontDescriptorCreateCopyWithAttributes(
        UIFont.systemFont(ofSize: 16).fontDescriptor as CTFontDescriptor,
        [kCTFontVariationAttribute: [NSNumber(value: FontFaceAttributes.widthAxis): NSNumber(value: wdth)]] as CFDictionary
    )
    return zeroWidth(in: CTFontCreateWithFontDescriptor(descriptor, 16, nil))
}

/// Font files of the fixtures.
let fontFixtures = Fixtures(path: "Fonts")

/// Returns a `@font-face` rule for a font file of the fixtures.
func fontFace(_ file: String, weight: CSSStandardFontWeight? = nil, style: CSSFontStyle? = nil) -> CSSFontFace {
    CSSFontFace(file: fontFixtures.url(for: file), style: style, weight: weight.map { .standard($0) })
}

/// Regular, bold and italic faces of Literata Fixture.
let literataFaces = [
    fontFace("LiterataFixture-Regular.ttf", weight: .normal),
    fontFace("LiterataFixture-Bold.ttf", weight: .bold),
    fontFace("LiterataFixture-Italic.ttf", weight: .normal, style: .italic),
]

/// Regular and bold faces of Literata Fixture, in two declarations.
let splitLiterata = [
    makeDeclaration(fontFace("LiterataFixture-Regular.ttf", weight: .normal)),
    makeDeclaration(fontFace("LiterataFixture-Bold.ttf", weight: .bold)),
]

/// Returns a declaration with the given `@font-face` rules, of Bookish by
/// default.
func makeDeclaration(_ fontFaces: CSSFontFace..., fontFamily: FontFamily = "Bookish", alternates: [FontFamily] = []) -> AnyHTMLFontFamilyDeclaration {
    makeDeclaration(fontFaces, fontFamily: fontFamily, alternates: alternates)
}

/// Returns a declaration with the given `@font-face` rules, of Bookish by
/// default.
func makeDeclaration(_ fontFaces: [CSSFontFace], fontFamily: FontFamily = "Bookish", alternates: [FontFamily] = []) -> AnyHTMLFontFamilyDeclaration {
    CSSFontFamilyDeclaration(fontFamily: fontFamily, alternates: alternates, fontFaces: fontFaces).eraseToAnyHTMLFontFamilyDeclaration()
}

/// Returns a declaration of Bookish in the variable font Open Sans Fixture,
/// with the given `font-weight` descriptor.
func openSans(weight: CSSFontWeight?) -> AnyHTMLFontFamilyDeclaration {
    makeDeclaration(CSSFontFace(file: fontFixtures.url(for: "OpenSansFixture-Variable.ttf"), weight: weight))
}

/// Returns the width of a `0` at 16pt in the first font of a font file of
/// the fixtures, with the given variation axes.
func zeroWidth(inFontFile file: String, wght: Double? = nil, wdth: Double? = nil) -> Double {
    // `try!`, as it is evaluated in the arguments of `@Test`, which can't
    // throw.
    let data = try! Data(contentsOf: fontFixtures.url(for: file).url)
    var descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData)!
    var variations: [NSNumber: NSNumber] = [:]
    if let wght {
        variations[NSNumber(value: FontFaceAttributes.weightAxis)] = NSNumber(value: wght)
    }
    if let wdth {
        variations[NSNumber(value: FontFaceAttributes.widthAxis)] = NSNumber(value: wdth)
    }
    if !variations.isEmpty {
        descriptor = CTFontDescriptorCreateCopyWithAttributes(descriptor, [kCTFontVariationAttribute: variations] as CFDictionary)
    }
    return zeroWidth(in: CTFontCreateWithFontDescriptor(descriptor, 16, nil))
}

/// Returns the width of a `0` in `font`.
func zeroWidth(in font: CTFont) -> Double {
    var character = UniChar(("0" as Unicode.Scalar).value)
    var glyph = CGGlyph()
    #expect(CTFontGetGlyphsForCharacters(font, &character, &glyph, 1))
    var advance = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
    return advance.width
}
