//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreText
import Foundation
import ReadiumShared
import UIKit

/// Measures the width of the characters counted by the EPUB line lengths, as
/// rendered in the web views.
///
/// A character is a `0` (the CSS `ch` unit), measured with CoreText in the
/// first family of the `font-family` stack which can be measured, or a
/// full-width ideograph of 1em (the CSS `ic` unit) with the CJK stylesheets.
///
/// A family of the stack is measured either in the fonts installed on the
/// device, or in the font files of a family declared by the app in
/// `fontFamilyDeclarations`, read with CoreText without registering them.
/// The faces of a declared family come from every declaration with its name,
/// compared case-insensitively like the CSS family names, in the order they
/// are injected. Like WebKit, the faces of a `CSSFontFamilyDeclaration` get
/// the weight and style of their `@font-face` rules, whatever is written in
/// the files, and each rule uses the first of its sources CoreText can read.
/// Among faces equally close to the requested font, the last one wins, like
/// the last `@font-face` rule. As in CSS, an italic face is used only when
/// the family has no upright face. A declared family whose files CoreText
/// can't read is skipped like a family which is not installed. A declared
/// family without local font files adds no `@font-face` rule which can be
/// measured, so it is looked up in the installed fonts like any other family.
///
/// The font files are read the first time a measurement needs them, once
/// each. With a `CSSFontFamilyDeclaration`, only the files of the
/// `@font-face` rule matching the requested font are read, as the rules are
/// matched on their descriptors. With other declarations, every file is read
/// to match the attributes written in it.
///
/// Like WebKit, a face lighter than 600 used for a weight of 600 or more is
/// emboldened, which widens each glyph by 1/36em (synthetic bold). A face of
/// a `@font-face` rule is as heavy as its `font-weight` descriptor. Without
/// one, only the `wght` axis of a variable font makes it bold, not the traits
/// of a static bold font. With a `zoom` on `body` (iPad), the glyphs are
/// measured at 9pt at least, as WebKit doesn't zoom out the text below its
/// minimum logical font size.
///
/// The fallbacks follow the font WebKit renders in each case:
///
/// - With a `fontFamily` setting whose stack has no family which can be
///   measured, Times. Readium CSS sets
///   `font-family: var(--USER__fontFamily) !important` without a generic
///   family at the end, so WebKit uses its standard font, Times on iOS.
/// - Without a `fontFamily` setting, Iowan Old Style. Readium CSS doesn't
///   override the font, so the text is in the publisher's fonts, which can't
///   be measured, or in the Readium CSS default `--RS__baseFontFamily`,
///   which starts with Iowan Old Style for Latin text. Other languages get
///   other defaults (e.g. Thonburi in Thai), measured in Iowan Old Style
///   anyway.
///
/// Iowan Old Style is also the last font tried after Times, then a constant
/// width, but they are not reached with the fonts installed on iOS.
///
/// See `docs/adr/0002-line-lengths-measured-with-coretext.md` for the
/// rationale and the known divergences from WebKit.
final class CharacterWidthResolver: Sendable {
    /// Font size of the text at a 100% `fontSize` setting, in points. A CSS
    /// px is a point in the web views.
    private static let baseFontSize: Double = 16

    /// Width of a `0` in Iowan Old Style, in ems: 65 of them measure 578pt
    /// at the 16pt base font size. Used only when no font can be measured,
    /// which doesn't happen with the fonts installed on iOS.
    private static let iowanCharacterWidth: Double = 578 / 65 / baseFontSize

    /// Smallest font size WebKit renders with a `zoom`, in points (its
    /// minimum logical font size).
    private static let minimumZoomedFontSize: Double = 9

    /// Font of the text, from the settings.
    struct Font: Hashable, Sendable {
        /// Font family, or `nil` for the publisher's fonts.
        let family: FontFamily?

        /// CSS `font-weight`.
        let weight: Double

        /// CSS `font-stretch`, in percent.
        let width: Double

        /// Font size, in points.
        let size: Double

        /// - Parameters:
        ///   - family: `fontFamily` setting, `nil` for the publisher's fonts.
        ///   - fontWeight: `fontWeight` setting, a factor of the normal
        ///     weight.
        ///   - fontWidth: `fontWidth` setting, a factor of the normal width.
        ///   - fontSize: `fontSize` setting, a factor of the base font size.
        init(family: FontFamily?, fontWeight: Double?, fontWidth: Double?, fontSize: Double) {
            self.family = family
            // Same values as the `--USER__fontWeight` and `--USER__fontWidth`
            // properties set by `ReadiumCSS.update`.
            weight = Double(ReadiumCSS.fontWeight(fontWeight) ?? CSSStandardFontWeight.normal.rawValue)
            width = fontWidth.takeIf { !$0.isNaN }.map { $0 * 100 } ?? 100
            size = CharacterWidthResolver.baseFontSize * fontSize
        }

        fileprivate init(family: FontFamily?, weight: Double, width: Double, size: Double) {
            self.family = family
            self.weight = weight
            self.width = width
            self.size = size
        }
    }

    private let fontFamilyDeclarations: [AnyHTMLFontFamilyDeclaration]
    private let state = Mutex(State())

    private struct State {
        /// Widths of a `0`, in points.
        var zeroWidths: [Font: Double] = [:]
        /// Faces of the installed families and system fonts. A family which
        /// is not installed has no faces.
        var families: [FamilySource: [Face]] = [:]
        /// Fonts of the font files of the declared families.
        var fontFiles: [FileURL: FontFile] = [:]
    }

    init(fontFamilyDeclarations: [AnyHTMLFontFamilyDeclaration] = []) {
        self.fontFamilyDeclarations = fontFamilyDeclarations
    }

    /// Returns the width of one character of the line lengths in `font`, in
    /// points, as rendered with the letter spacing.
    ///
    /// - Parameters:
    ///   - letterSpacing: Letter spacing in rem, or `nil` when it doesn't
    ///     apply.
    ///   - bodyZoom: `zoom` applied by Readium CSS on `body`, see
    ///     `ReadiumCSS.bodyZoom(fontSize:userInterfaceIdiom:)`. With a zoom,
    ///     the glyphs are measured at 9pt at least, the minimum logical font
    ///     size of WebKit.
    ///   - isCJK: Whether the text is laid out with the CJK stylesheets.
    func characterWidth(in font: Font, letterSpacing: Double?, bodyZoom: Double, isCJK: Bool) -> Double {
        var font = font
        // WebKit doesn't scale the text below its minimum logical font size
        // with the `zoom` on `body`, while the lengths are scaled.
        if bodyZoom != 1, font.size > 0, font.size < Self.minimumZoomedFontSize {
            font = Font(family: font.family, weight: font.weight, width: font.width, size: Self.minimumZoomedFontSize)
        }

        let glyphWidth = isCJK
            // A full-width ideograph is 1em wide (the CSS `ic` unit).
            ? font.size
            // The width of a `0` (the CSS `ch` unit).
            : zeroWidth(in: font)

        // The letter spacing is a rem length, so it follows the `zoom` on
        // `body` but not the `-webkit-text-size-adjust` of the iOS patch. It
        // isn't clamped by the preferences, so it can be NaN.
        guard let letterSpacing, !letterSpacing.isNaN else {
            return glyphWidth
        }
        return glyphWidth + letterSpacing * Self.baseFontSize * bodyZoom
    }

    /// Returns the width of a `0` in `font`, from the cache when possible.
    ///
    /// The lock is not held while CoreText looks up and measures the fonts,
    /// so a width can occasionally be measured twice.
    private func zeroWidth(in font: Font) -> Double {
        guard font.size.isFinite, font.size > 0 else {
            return Self.iowanCharacterWidth * font.size
        }
        if let cached = state.withLock({ $0.zeroWidths[font] }) {
            return cached
        }

        let width = measureZeroWidth(in: font)
        state.withLock { $0.zeroWidths[font] = width }
        return width
    }

    /// Measures a `0` in the first family of the font stack of `font` which
    /// can be measured.
    private func measureZeroWidth(in font: Font) -> Double {
        var sources: [FamilySource] = []
        if let family = font.family {
            sources = ReadiumCSS.resolveFontStack(of: family, declarations: fontFamilyDeclarations)
                .map(source(of:))
            // The standard font of WebKit, used when no family of the stack
            // can be measured.
            sources.append(.installed("times"))
        }
        // The Readium CSS default font for Latin text, standing in for the
        // publisher's fonts. Also the last resort after Times.
        sources.append(.installed(FontFamily.iowanOldStyle.rawValue.lowercased()))

        for source in sources {
            if let width = measureZeroWidth(in: source, font: font) {
                return width
            }
        }
        return Self.iowanCharacterWidth * font.size
    }

    /// Measures a `0` in the face of the family `source` the closest to
    /// `font`, or returns `nil` if the family has no faces.
    private func measureZeroWidth(in source: FamilySource, font: Font) -> Double? {
        guard let face = face(of: source, weight: font.weight, width: font.width) else {
            return nil
        }
        return face.zeroWidth(weight: font.weight, width: font.width, size: font.size)
    }

    /// Returns the face of the family `source` the closest to the requested
    /// CSS `weight` and `width`, or `nil` if the family has no faces.
    private func face(of source: FamilySource, weight: Double, width: Double) -> Face? {
        let faces: [Face]
        switch source {
        case let .declared(name):
            return face(ofDeclaredFamily: name, weight: weight, width: width)
        case let .installed(name):
            faces = cachedFaces(of: source) { Self.faces(ofInstalledFamily: name) }
        case let .system(design):
            faces = cachedFaces(of: source) { Self.faces(ofSystemDesign: design) }
        }
        return FontFaceAttributes.nearest(in: faces, weight: weight, width: width, attributes: \.attributes)
    }

    /// Returns the face of the family declared by the app with the given
    /// name the closest to the requested CSS `weight` and `width`, like in
    /// WebKit.
    ///
    /// The `@font-face` rules are matched on their descriptors, whatever is
    /// written in the files, so only the sources of the matched rule are
    /// read. When none can be read, the rule is skipped and the remaining
    /// faces are matched again.
    private func face(ofDeclaredFamily name: String, weight: Double, width: Double) -> Face? {
        // The faces equally close to the requested font go to the first one,
        // while the last face wins, like the last `@font-face` rule in CSS.
        var candidates = Array(declaredFaces(ofFamily: name).reversed())
        while let index = FontFaceAttributes.nearest(in: Array(candidates.indices), weight: weight, width: width, attributes: { candidates[$0].attributes }) {
            if let face = face(of: candidates[index]) {
                return face
            }
            candidates.remove(at: index)
        }
        return nil
    }

    /// A face of a declared family, matched on its attributes before its
    /// font is read.
    private enum DeclaredFace {
        /// A `@font-face` rule of a `CSSFontFamilyDeclaration`, whose sources
        /// are read only when it is matched.
        case fontFace(CSSFontFace)
        /// A font of another declaration, read to get its attributes.
        case face(Face)

        var attributes: FontFaceAttributes {
            switch self {
            case let .fontFace(fontFace): FontFaceAttributes(fontFace: fontFace)
            case let .face(face): face.attributes
            }
        }
    }

    /// Returns the faces of every declaration of the family with the given
    /// name, in the order they are injected in the resources.
    ///
    /// The faces of a `CSSFontFamilyDeclaration` are its `@font-face` rules.
    /// The faces of another declaration are the fonts of its files, whatever
    /// their family name, with the attributes read from the files.
    private func declaredFaces(ofFamily name: String) -> [DeclaredFace] {
        declarations(named: name).flatMap { declaration -> [DeclaredFace] in
            // A downcast rather than a public protocol requirement exposing
            // the `@font-face` rules.
            if let declaration = declaration.declaration as? CSSFontFamilyDeclaration {
                return declaration.fontFaces.map { .fontFace($0) }
            }
            return declaration.fontFiles
                .flatMap(fontDescriptors(in:))
                .map { .face(Face(descriptor: $0)) }
        }
    }

    /// Returns the font of a declared face, or `nil` when it can't be read.
    /// The font of a `@font-face` rule is the first font of its first source
    /// CoreText can read.
    private func face(of declaredFace: DeclaredFace) -> Face? {
        switch declaredFace {
        case let .fontFace(fontFace):
            for file in fontFace.fontFiles {
                if let descriptor = fontDescriptors(in: file).first {
                    return Face(descriptor: descriptor, fontFace: fontFace)
                }
            }
            return nil
        case let .face(face):
            return face
        }
    }

    // MARK: - Font families

    /// Source of the faces of a font family.
    private enum FamilySource: Hashable {
        /// A family installed on the device, by lowercased name.
        case installed(String)
        /// The system font with the given design.
        case system(SystemDesign)
        /// A family declared by the app in `fontFamilyDeclarations`, by
        /// name with its ASCII letters lowercased.
        case declared(String)
    }

    private enum SystemDesign: Hashable {
        case `default`, serif, monospaced, rounded

        var uiDesign: UIFontDescriptor.SystemDesign {
            switch self {
            case .default: return .default
            case .serif: return .serif
            case .monospaced: return .monospaced
            case .rounded: return .rounded
            }
        }
    }

    /// Returns the source of a family of the CSS `font-family` stack.
    private func source(of family: String) -> FamilySource {
        // A declared family with font files hides an installed family with
        // the same name, as its `@font-face` rules do in WebKit.
        if declarations(named: family).contains(where: { !$0.fontFiles.isEmpty }) {
            return .declared(family.asciiLowercased)
        }

        // The CSS keywords are case-insensitive. The generic families are the
        // fonts WebKit renders on iOS, except `fantasy`.
        let family = family.lowercased()
        switch family {
        case "serif":
            return .installed("times")
        case "sans-serif":
            return .installed("helvetica")
        case "monospace":
            // Not Courier: rendered by WebKit at 16px, a `0` is 9.6328pt
            // wide, as in Menlo, while it is 9.6016pt in Courier.
            return .installed("menlo")
        case "cursive":
            return .installed("snell roundhand")
        case "fantasy":
            // WebKit doesn't render `fantasy` in Papyrus on iOS, nor in any
            // installed font found to match its widths, so its font is
            // unknown. Papyrus is a stand-in.
            return .installed("papyrus")
        case "system-ui", "-apple-system", "ui-sans-serif":
            return .system(.default)
        case "ui-serif":
            return .system(.serif)
        case "ui-monospace":
            return .system(.monospaced)
        case "ui-rounded":
            return .system(.rounded)
        default:
            return .installed(family)
        }
    }

    /// Returns the faces of the family `source`, from the cache when
    /// possible, otherwise from `makeFaces`.
    private func cachedFaces(of source: FamilySource, _ makeFaces: () -> [Face]) -> [Face] {
        if let cached = state.withLock({ $0.families[source] }) {
            return cached
        }

        let faces = makeFaces()
        state.withLock { $0.families[source] = faces }
        return faces
    }

    /// Returns the faces of a font family installed on the device, its
    /// default face first.
    ///
    /// Unlike `CTFontCreateWithName`, which silently substitutes a missing
    /// family, matching the family name returns no faces when the family is
    /// not installed. It also finds a family by its localized name, or by an
    /// alias such as Times for Times New Roman, like WebKit.
    private static func faces(ofInstalledFamily name: String) -> [Face] {
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: name] as CFDictionary)
        let mandatoryAttributes = Set([kCTFontFamilyNameAttribute as String]) as CFSet
        guard
            let matches = CTFontDescriptorCreateMatchingFontDescriptors(descriptor, mandatoryAttributes) as? [CTFontDescriptor],
            !matches.isEmpty
        else {
            return []
        }

        // The faces equally close to the requested font go to the first one,
        // so they are sorted instead of relying on the order of CoreText.
        let defaultFace = CTFontDescriptorCreateMatchingFontDescriptor(descriptor, mandatoryAttributes)
            .flatMap(postScriptName(of:))
        let sorted = matches
            .map { (name: postScriptName(of: $0) ?? "", descriptor: $0) }
            .sorted { lhs, rhs in
                if (lhs.name == defaultFace) != (rhs.name == defaultFace) {
                    return lhs.name == defaultFace
                }
                return lhs.name < rhs.name
            }
        return sorted.map { Face(descriptor: $0.descriptor) }
    }

    private static func postScriptName(of descriptor: CTFontDescriptor) -> String? {
        CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String
    }

    /// Returns the declarations of the family with the given name, in the
    /// order they are injected in the resources. Like the CSS family names,
    /// the names are compared ASCII case-insensitively.
    private func declarations(named name: String) -> [AnyHTMLFontFamilyDeclaration] {
        let name = name.asciiLowercased
        return fontFamilyDeclarations.filter { $0.fontFamily.rawValue.asciiLowercased == name }
    }

    /// Returns the descriptors of the fonts in a font file, from the cache
    /// when possible.
    private func fontDescriptors(in file: FileURL) -> [CTFontDescriptor] {
        if let cached = state.withLock({ $0.fontFiles[file] }) {
            return cached.descriptors
        }

        let fontFile = FontFile(file: file)
        state.withLock { $0.fontFiles[file] = fontFile }
        return fontFile.descriptors
    }

    /// Returns the variable face of the system font with the given design.
    private static func faces(ofSystemDesign design: SystemDesign) -> [Face] {
        guard let descriptor = UIFont.systemFont(ofSize: baseFontSize).fontDescriptor.withDesign(design.uiDesign) else {
            return []
        }
        return [Face(descriptor: descriptor as CTFontDescriptor)]
    }
}

/// Fonts read from a font file, without registering them.
///
/// CoreText font descriptors are immutable and can be used from any thread.
private struct FontFile: @unchecked Sendable {
    /// Descriptors of the fonts, empty when CoreText can't read the file.
    let descriptors: [CTFontDescriptor]

    init(file: FileURL) {
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file.url as CFURL) as? [CTFontDescriptor] ?? []

        // A variable font has a descriptor for each of its named instances,
        // with their variations. Only its default instance is kept, as the
        // variations are set from the requested font.
        let defaultInstances = descriptors.filter {
            (CTFontDescriptorCopyAttribute($0, kCTFontVariationAttribute) as? [NSNumber: NSNumber])?.isEmpty ?? true
        }
        self.descriptors = defaultInstances.isEmpty ? descriptors : defaultInstances
    }
}

/// A face of a font family.
///
/// CoreText font descriptors are immutable and can be used from any thread.
private struct Face: @unchecked Sendable {
    let descriptor: CTFontDescriptor
    let attributes: FontFaceAttributes

    /// Variation axes of the face, when its descriptor has them (the system
    /// fonts and the variable font files). Otherwise they are read from the
    /// measured font.
    private let axes: [Int: ClosedRange<Double>]?

    /// CSS `font-weight` values the `wght` axis is limited to, from the
    /// `font-weight` descriptor of a `@font-face` rule.
    private let weightLimits: ClosedRange<Double>?

    /// Whether the face is from a `@font-face` rule, whose weight doesn't
    /// come from the traits of the font.
    private let isFontFace: Bool

    /// Lightest CSS `font-weight` WebKit considers bold.
    private static let boldWeight: Double = 600

    /// Width added to each glyph by WebKit when it emboldens a face, in ems.
    private static let syntheticBoldOffset: Double = 1 / 36

    /// A face with the attributes read from the font.
    init(descriptor: CTFontDescriptor) {
        self.descriptor = descriptor
        axes = Self.variationAxes(of: descriptor)
        attributes = FontFaceAttributes(descriptor: descriptor, axes: axes ?? [:])
        weightLimits = nil
        isFontFace = false
    }

    /// A face with the attributes of a `@font-face` rule.
    init(descriptor: CTFontDescriptor, fontFace: CSSFontFace) {
        self.descriptor = descriptor
        axes = Self.variationAxes(of: descriptor)
        attributes = FontFaceAttributes(fontFace: fontFace)
        // Like WebKit, the requested weight is limited to the `font-weight`
        // descriptor when there is one, otherwise only to the axis.
        weightLimits = fontFace.weight != nil ? attributes.weight : nil
        isFontFace = true
    }

    /// Returns whether the traits of the font are bold: its bold symbolic
    /// trait, or its weight trait.
    private static func hasBoldTraits(_ descriptor: CTFontDescriptor) -> Bool {
        let traits = CTFontDescriptorCopyAttribute(descriptor, kCTFontTraitsAttribute) as? [String: Any] ?? [:]
        let symbolicTraits = (traits[kCTFontSymbolicTrait as String] as? NSNumber)?.uint32Value ?? 0
        let weightTrait = (traits[kCTFontWeightTrait as String] as? NSNumber)?.doubleValue ?? 0
        return symbolicTraits & CTFontSymbolicTraits.traitBold.rawValue != 0
            || FontFaceAttributes.cssWeight(ofTrait: weightTrait) >= boldWeight
    }

    private static func variationAxes(of descriptor: CTFontDescriptor) -> [Int: ClosedRange<Double>]? {
        CTFontDescriptorCopyAttribute(descriptor, kCTFontVariationAxesAttribute)
            .map(FontFaceAttributes.variationAxes)
    }

    /// Returns the width of a `0` in this face at `size`, with its `wght` and
    /// `wdth` variation axes, if any, set to the requested CSS `weight` and
    /// `width`. The optical size follows the font size. The synthetic bold of
    /// WebKit is included.
    func zeroWidth(weight: Double, width: Double, size: Double) -> Double? {
        guard let glyph = zeroGlyph(weight: weight, width: width, size: size) else {
            return nil
        }

        // Like WebKit, a face of a `@font-face` rule is bold when its
        // `font-weight` descriptor reaches the bold weight. Without
        // descriptor, when the `wght` axis of the font does: the traits of a
        // static bold font don't count. Another face is bold when its font
        // is, with its traits or its `wght` axis. Checked with the WebKit of
        // iOS 27.2, while the one of iOS 26.5 emboldens a variable font
        // without descriptor too.
        let isBold = if let weightLimits {
            weightLimits.upperBound >= Self.boldWeight
        } else {
            (!isFontFace && Self.hasBoldTraits(descriptor)) || (glyph.weightAxis?.upperBound ?? 0) >= Self.boldWeight
        }
        let isEmboldened = weight >= Self.boldWeight && !isBold
        return isEmboldened ? glyph.advance + size * Self.syntheticBoldOffset : glyph.advance
    }

    /// Returns the advance of the `0` glyph, see `zeroWidth(weight:width:size:)`,
    /// and the range of the `wght` axis of the font, if any.
    private func zeroGlyph(weight: Double, width: Double, size: Double) -> (advance: Double, weightAxis: ClosedRange<Double>?)? {
        var font: CTFont?
        let axes: [Int: ClosedRange<Double>]
        if let descriptorAxes = self.axes {
            axes = descriptorAxes
        } else {
            // Without axes in the descriptor, they are read only for the
            // measured face, as reading them for every face of a family
            // requires to create a font for each.
            let defaultFont = CTFontCreateWithFontDescriptor(descriptor, size, nil)
            font = defaultFont
            axes = FontFaceAttributes.variationAxes(CTFontCopyVariationAxes(defaultFont))
        }

        var variations: [NSNumber: NSNumber] = [:]
        if let range = axes[FontFaceAttributes.weightAxis] {
            let weight = weightLimits.map { weight.clamped(to: $0) } ?? weight
            variations[NSNumber(value: FontFaceAttributes.weightAxis)] = NSNumber(value: weight.clamped(to: range))
        }
        if let range = axes[FontFaceAttributes.widthAxis] {
            variations[NSNumber(value: FontFaceAttributes.widthAxis)] = NSNumber(value: width.clamped(to: range))
        }
        if !variations.isEmpty {
            let variableDescriptor = CTFontDescriptorCreateCopyWithAttributes(descriptor, [kCTFontVariationAttribute: variations] as CFDictionary)
            font = CTFontCreateWithFontDescriptor(variableDescriptor, size, nil)
        }
        let measuredFont = font ?? CTFontCreateWithFontDescriptor(descriptor, size, nil)

        var character = UniChar(("0" as Unicode.Scalar).value)
        var glyph = CGGlyph()
        guard CTFontGetGlyphsForCharacters(measuredFont, &character, &glyph, 1) else {
            return nil
        }
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(measuredFont, .horizontal, &glyph, &advance, 1)
        return (advance: Double(advance.width), weightAxis: axes[FontFaceAttributes.weightAxis])
    }
}

/// Attributes of a font face used to match it with a requested font.
struct FontFaceAttributes: Equatable, Sendable {
    /// CSS `font-weight` values covered by the face: a range with a `wght`
    /// variation axis.
    var weight: ClosedRange<Double>

    /// CSS `font-stretch` percentages covered by the face: a range with a
    /// `wdth` variation axis.
    var width: ClosedRange<Double>

    var isItalic: Bool

    init(weight: ClosedRange<Double>, width: ClosedRange<Double>, isItalic: Bool) {
        self.weight = weight
        self.width = width
        self.isItalic = isItalic
    }

    /// Reads the attributes of an installed font face from its traits, and
    /// from its variation `axes`, by identifier.
    init(descriptor: CTFontDescriptor, axes: [Int: ClosedRange<Double>]) {
        let traits = CTFontDescriptorCopyAttribute(descriptor, kCTFontTraitsAttribute) as? [String: Any] ?? [:]
        let weightTrait = (traits[kCTFontWeightTrait as String] as? NSNumber)?.doubleValue ?? 0
        let widthTrait = (traits[kCTFontWidthTrait as String] as? NSNumber)?.doubleValue ?? 0
        let symbolicTraits = (traits[kCTFontSymbolicTrait as String] as? NSNumber)?.uint32Value ?? 0

        self.init(
            weight: axes[Self.weightAxis] ?? Self.cssWeight(ofTrait: weightTrait).singleValueRange,
            width: axes[Self.widthAxis] ?? Self.cssWidth(ofTrait: widthTrait).singleValueRange,
            isItalic: symbolicTraits & CTFontSymbolicTraits.traitItalic.rawValue != 0
        )
    }

    /// Reads the attributes of a face from the descriptors of its
    /// `@font-face` rule. Like in WebKit, a missing descriptor has the CSS
    /// initial value, `normal`. `CSSFontFace` has no `font-stretch`
    /// descriptor.
    init(fontFace: CSSFontFace) {
        let weight: ClosedRange<Double> = switch fontFace.weight {
        case let .standard(weight):
            Double(weight.rawValue).singleValueRange
        case let .variable(range):
            Double(range.lowerBound) ... Double(range.upperBound)
        case nil:
            Double(CSSStandardFontWeight.normal.rawValue).singleValueRange
        }
        self.init(weight: weight, width: 100 ... 100, isItalic: fontFace.style == .italic)
    }

    static let weightAxis = 0x7767_6874 // 'wght'
    static let widthAxis = 0x7764_7468 // 'wdth'

    /// Returns the ranges of the variation axes, by identifier.
    static func variationAxes(_ axes: CFTypeRef?) -> [Int: ClosedRange<Double>] {
        var ranges: [Int: ClosedRange<Double>] = [:]
        for axis in axes as? [[String: Any]] ?? [] {
            guard
                let identifier = (axis[kCTFontVariationAxisIdentifierKey as String] as? NSNumber)?.intValue,
                let minimum = (axis[kCTFontVariationAxisMinimumValueKey as String] as? NSNumber)?.doubleValue,
                let maximum = (axis[kCTFontVariationAxisMaximumValueKey as String] as? NSNumber)?.doubleValue,
                minimum <= maximum
            else {
                continue
            }
            ranges[identifier] = minimum ... maximum
        }
        return ranges
    }

    // MARK: Font matching

    /// Returns the face the closest to the requested CSS `weight` and
    /// `width`, following the CSS font matching algorithm: first the width,
    /// then the upright faces, then the weight. The faces equally close go
    /// to the first one.
    ///
    /// See https://www.w3.org/TR/css-fonts-4/#font-style-matching
    static func nearest<Face>(
        in faces: [Face],
        weight: Double,
        width: Double,
        attributes: (Face) -> FontFaceAttributes
    ) -> Face? {
        var candidates = nearest(faces, to: width, in: { attributes($0).width }) { value in
            // Narrower widths first when the requested width is condensed,
            // wider widths first otherwise.
            width <= 100 ? (value < width ? 0 : 1) : (value > width ? 0 : 1)
        }

        let upright = candidates.filter { !attributes($0).isItalic }
        if !upright.isEmpty {
            candidates = upright
        }

        candidates = nearest(candidates, to: weight, in: { attributes($0).weight }) { value in
            if (400 ... 500).contains(weight) {
                // Heavier weights up to 500 first, then lighter, then the
                // heavier weights above 500.
                if value > weight, value <= 500 {
                    return 0
                }
                return value < weight ? 1 : 2
            } else if weight < 400 {
                // Lighter weights first, then heavier.
                return value < weight ? 0 : 1
            } else {
                // Heavier weights first, then lighter.
                return value > weight ? 0 : 1
            }
        }

        return candidates.first
    }

    /// Keeps the faces whose `range` is the closest to `desired`, in order.
    ///
    /// The faces covering `desired` are the closest. The other ones are
    /// sorted by `group`, the order of preference of a value which is not
    /// `desired`, then by distance.
    private static func nearest<Face>(
        _ faces: [Face],
        to desired: Double,
        in range: (Face) -> ClosedRange<Double>,
        group: (Double) -> Int
    ) -> [Face] {
        func rank(_ face: Face) -> (Int, Double) {
            let value = desired.clamped(to: range(face))
            return value == desired ? (0, 0) : (group(value) + 1, abs(value - desired))
        }

        guard let best = faces.map(rank).min(by: <) else {
            return []
        }
        return faces.filter { rank($0) == best }
    }

    /// CSS weights of the CoreText weight traits used by the system fonts,
    /// such as `UIFont.Weight.ultraLight` (-0.8) for 100.
    private static let weightTraits: [(trait: Double, weight: Double)] = [
        (-1, 1), (-0.8, 100), (-0.6, 200), (-0.4, 300), (0, 400),
        (0.23, 500), (0.3, 600), (0.4, 700), (0.56, 800), (0.62, 900), (1, 1000),
    ]

    /// Returns the CSS `font-weight` of a CoreText weight trait, interpolated
    /// between the weights of the system fonts.
    fileprivate static func cssWeight(ofTrait trait: Double) -> Double {
        let trait = trait.clamped(to: -1 ... 1)
        guard let upper = weightTraits.firstIndex(where: { trait <= $0.trait }), upper > 0 else {
            return weightTraits[0].weight
        }
        let (t0, w0) = weightTraits[upper - 1]
        let (t1, w1) = weightTraits[upper]
        return w0 + (trait - t0) / (t1 - t0) * (w1 - w0)
    }

    /// Returns the CSS `font-stretch` percentage of a CoreText width trait,
    /// e.g. 80% for the condensed faces of Avenir Next (-0.2).
    private static func cssWidth(ofTrait trait: Double) -> Double {
        100 * (1 + trait.clamped(to: -1 ... 1))
    }
}

private extension Double {
    var singleValueRange: ClosedRange<Double> {
        self ... self
    }
}

private extension String {
    /// The string with its ASCII letters lowercased, to compare CSS names,
    /// which are ASCII case-insensitive.
    var asciiLowercased: String {
        String(String.UnicodeScalarView(unicodeScalars.map { scalar in
            ("A" ... "Z").contains(scalar) ? Unicode.Scalar(scalar.value + 32)! : scalar
        }))
    }
}
