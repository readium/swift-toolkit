# Line lengths measured with CoreText, emulating WebKit

The EPUB line length preferences (`optimalLineLength`, `minimalLineLength`,
`maximalLineLength`) are counts of a reference character width, which
`CharacterWidthResolver` measures synchronously with CoreText in the font
WebKit renders. The character is the default `0` glyph (the CSS `ch` unit),
without the oldstyle figures Readium CSS sets on `body`, as it stands in for
the width of the letters. CJK layouts use 1em (the CSS `ic` unit), without
measurement. The letter spacing is added.

The resolver emulates how WebKit on iOS selects a font, including the app
fonts of `fontFamilyDeclarations` read from their files, and falls back as
WebKit does.

## Why

A fixed width ignores the font: a narrow or wide font gets the same line
length in points, so a different number of characters per line. Measuring in
a hidden `WKWebView` would be exact, but it is asynchronous, has a lifecycle
to manage and is hard to test, while the layout needs the width
synchronously. CoreText keeps the layout synchronous and deterministic, and
can be unit tested with font fixtures. Reading a font file is fast enough to
happen during the first layout that needs it, so there is no preload.

## Consequences

The resolver must track the behaviour of WebKit and Readium CSS. As WebKit
can change between iOS versions, it follows the latest one. A few cases
diverge: `system-ui` with a `fontWidth` is slightly narrower, and `fantasy`,
whose font in WebKit is unknown, is measured in Papyrus. The publisher's fonts
can't be measured, so a reference font is used instead. The declared fonts
without local files, such as remote fonts, are looked up in the installed
fonts like any other family. The type documentation of
`CharacterWidthResolver` details the rules.

The executable specification is an opt-in suite rendering the character in a
real navigator and comparing it with the resolver
(`Tests/NavigatorTests/EPUB/CSS/CharacterWidthResolverWebKitTests.swift`, see
its documentation to run it). Run it on iPad and iPhone when changing the
resolver or Readium CSS, and after an iOS update.
