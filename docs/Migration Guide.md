# Migration Guide

All migration steps necessary in reading apps to upgrade to major versions of the Swift Readium toolkit will be documented in this file.

## Upgrading with an AI agent

The `upgrade-readium` skill helps a coding agent upgrade Readium to a newer version in your app, by following this guide. It updates the dependency, adapts your code and migrates the data of your users. It asks for your decisions before making any change, and never commits.

With [Claude Code](https://claude.com/product/claude-code), install the plugin from a terminal:

```sh
claude plugin marketplace add readium/swift-toolkit
claude plugin install readium-swift@readium-swift
```

Then start Claude Code in your app's repository, and run the skill with the version you want to upgrade to:

```
/readium-swift:upgrade-readium 4.0
```

With another coding agent, install the skill with [`skills`](https://github.com/vercel-labs/skills), then ask your agent to upgrade Readium:

```
npx skills add readium/swift-toolkit --skill upgrade-readium -g
```

The `-g` option installs it in your home folder, to not add files to your app's repository. You can also copy the [`upgrade-readium` folder](../skills/upgrade-readium) to the skills folder of your agent, in your home folder.

## Unreleased

### Language

`Language` is now parsed from its BCP 47 tag. Create a language with its tag, and read it with `tag`.

```diff
-let language = Language(code: .bcp47("en-US"))
+let language = Language("en-US")
-let tag = language.code.bcp47
+let tag = language.tag
```

`removingRegion()` is renamed to `primaryLanguage`, with the same behaviour. For example, to select a TTS voice for all the regions of its language:

```diff
-synthesizer.config.voices[voice.language.removingRegion()] = voice.id
+synthesizer.config.voices[voice.language.primaryLanguage] = voice.id
```

### Changes in the Preferences API

#### Preferences are no longer `Codable`

`EPUBPreferences`, `PDFPreferences`, `AudioPreferences` and their value types (`Color`, `FontFamily`, `Fit`, `Spread`, etc.) are no longer `Codable`. Persisting the navigator preferences made them a storage format, which broke whenever a preference changed in Readium, and they rarely map 1-1 to the settings shown to your users (a theme, a dual-page toggle).

Your app now owns its settings model, which it persists the way it wants, and derives the preferences from it before submitting them to the navigator.

```swift
struct ReaderSettings: Codable {
    var fontSize: Double?
    var scroll: Bool?
    var language: String?

    func preferences() -> EPUBPreferences {
        EPUBPreferences(
            fontSize: fontSize,
            language: language.map { Language($0) },
            scroll: scroll
        )
    }
}
```

`ConfigurablePreferences.merging(_:)` and the `filterPublicationPreferences()` / `filterSharedPreferences()` methods of the `Preferences` types are removed. Store the preferences specific to a publication in your own model, [see the user guide](Guides/Navigator/Preferences.md#preferences-specific-to-a-publication) for the list.

##### Migrating the saved preferences

If you were directly persisting the preferences from Readium 3.x, you will need to migrate them to your own alternative model.

To read the preferences persisted with Readium 3.x, decode them once with `LegacyEPUBPreferences`, `LegacyPDFPreferences` or `LegacyAudioPreferences`. Then map them to your model, save it and delete the old data.

These types are snapshots of the 3.x `Preferences`: they hold the values as they were saved, including the removed preferences such as `theme` or `publisherStyles`, with their own nested types. See [Saved preferences](#saved-preferences) for the equivalent of the removed EPUB preferences.

```swift
if let data = UserDefaults.standard.data(forKey: "epubPreferences") {
    let legacy = try JSONDecoder().decode(LegacyEPUBPreferences.self, from: data)
    let settings = ReaderSettings(
        fontSize: legacy.fontSize,
        scroll: legacy.scroll,
        language: legacy.language
    )
    try save(settings)
    UserDefaults.standard.removeObject(forKey: "epubPreferences")
}
```

The `Legacy*Preferences` types will be removed in a future major version.

#### The preferences editors are removed

The preferences editors (e.g. `EPUBPreferencesEditor`) are removed, now that `Preferences` are not codable anymore. Your app owns the values chosen by the user in its settings model, so edit them as you see fit. The toolkit only tells which settings apply.

To check if a setting applies, get the settings that the navigator would apply with your preferences with `navigator.settings(for:)`, then call `isApplicable(_:)` on them. The navigator resolves them without changing its presentation. `isApplicable(_:)` on the settings replaces the `isEffective` property of the editors.

For example, a toggle for the scroll mode was built from `editor.scroll`, and its `commit` closure saved and submitted `editor.preferences`. It now edits your settings model, which you save and submit when it changes, and receives the settings resolved once for the whole screen with `navigator.settings(for:)`:

```diff
 struct ScrollToggle: View {
-    let preference: AnyPreference<Bool>
-    let commit: () -> Void
+    @Binding var settings: ReaderSettings
+    let navigatorSettings: EPUBSettings
 
     var body: some View {
         Toggle("Scroll", isOn: Binding(
-            get: { preference.value ?? preference.effectiveValue },
-            set: {
-                preference.set($0)
-                commit()
-            }
+            get: { settings.scroll ?? navigatorSettings.scroll },
+            set: { settings.scroll = $0 }
         ))
-        .disabled(!preference.isEffective)
+        .disabled(!navigatorSettings.isApplicable(\.scroll))
     }
 }
```

`isApplicable(_:)` tells whether a setting would apply if it was set. Unlike the `isEffective` property of the editors, it doesn't check whether the preference is set: for example, `textColor` is applicable in a reflowable publication even when unset.

The ranges, steps, supported values and formatting of the editors are choices of your user interface. The documentation of each property of the `Preferences` types suggests a range, a step and a starting value. There's no replacement for the `effectiveValue` of a preference: display the setting resolved by `settings(for:)`, or a starting value when it is `nil`. See [the user guide](Guides/Navigator/Preferences.md#build-a-user-settings-interface) for a complete example.

### Upgrade to Readium CSS v2

The EPUB navigator now uses Readium CSS v2. Several EPUB preferences are replaced or removed.

#### Readium CSS properties

The Readium CSS properties are now internal to the EPUB navigator, which sets them from the EPUB preferences. `EPUBNavigatorViewController.Configuration.readiumCSSRSProperties` is removed, as well as the `CSSRSProperties` and `CSSUserProperties` types.

If you customized the Readium CSS reading system properties, use the EPUB preferences or defaults instead.

#### Column count

`columnCount` is now an `Int?` instead of a `ColumnCount` enum, to support any number of columns. Use `nil` for an automatic number of columns, depending on the viewport size.

```diff
-preferences.columnCount = .auto
+preferences.columnCount = nil
-preferences.columnCount = .two
+preferences.columnCount = 2
```

#### Line length and page margins

The EPUB navigator now computes the number of columns and the line length of reflowable resources from the viewport size, the font and the new `optimalLineLength`, `minimalLineLength` and `maximalLineLength` preferences. They are numbers of characters per line, measured in the selected font, with default values depending on the device. `pageMargins` is now a factor applied to the minimal margins on each side of the lines, which are larger when the line length is limited. See [the Preferences guide](Guides/Navigator/Preferences.md#line-length-and-margins) for details.

By default, the lines are now limited to a maximal length, so wide screens display more columns or larger margins. They also have a minimal length, so fewer columns than the requested `columnCount` are displayed when the lines would be shorter than the minimal length. To let the lines take all the available width when you don't set the `maximalLineLength` preference, set its default value to `.infinity`. To always display the requested number of columns, set the default value of `minimalLineLength` to `0`:

```swift
let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: locator,
    config: .init(
        defaults: EPUBDefaults(
            maximalLineLength: .infinity,
            minimalLineLength: 0
        )
    )
)
```

#### Themes

The `theme` preference is removed from `EPUBPreferences`. Instead, a theme is a set of color preferences that your app applies together: `textColor` and `backgroundColor`, plus the new `linkColor` and `visitedColor`.

A color preference which is set overrides the colors of the publication. When unset, the colors of the publication are kept, so the previous `light` theme is the same as leaving the four colors unset.

To rebuild a theme picker in your app, these are the colors of the legacy themes:

| Theme   | `textColor` | `backgroundColor` | `linkColor` | `visitedColor` |
|---------|-------------|-------------------|-------------|----------------|
| `light` | unset       | unset             | unset       | unset          |
| `sepia` | `#121212`   | `#FAF4E8`         | unset       | unset          |
| `dark`  | `#FEFEFE`   | `#000000`         | `#63CAFF`   | `#0099E5`      |

```diff
-preferences.theme = .dark
+preferences.textColor = Color(hex: "#FEFEFE")
+preferences.backgroundColor = Color(hex: "#000000")
+preferences.linkColor = Color(hex: "#63CAFF")
+preferences.visitedColor = Color(hex: "#0099E5")
```

See [the Preferences guide](Guides/Navigator/Preferences.md#colors-and-themes) for an example of themes applied to the preferences.

The previous dark theme also inverted the gaiji (images used for the characters missing from the fonts in Japanese publications), unless the images were darkened. Set `invertGaiji` to `true` along with your dark colors to keep them readable.

##### Theme colors in your own CSS

If your own CSS uses the colors of the page, for example in a custom `HTMLDecorationTemplate`, it no longer follows the theme. For example, a label drawn over the page would keep a white background with a dark theme.

The `--RS__backgroundColor`, `--RS__textColor`, `--RS__linkColor` and `--RS__visitedColor` variables now only hold the default colors. Use the matching `--USER__` variable first, which is set only when the color preference is set:

```diff
-background-color: var(--RS__backgroundColor) !important
+background-color: var(--USER__backgroundColor, var(--RS__backgroundColor)) !important
```

The `readium-night-on` and `readium-sepia-on` flags are also removed from the `style` attribute of the root element. Replace the CSS rules using them with the variables above.

#### Image filters

`EPUBPreferences.imageFilter` is replaced with four independent preferences.

* `blendImages` blends the images with the background color when `true`.
* `darkenImages` reduces the brightness of the images by a percentage, from `0.0` to `1.0`.
* `invertGaiji` inverts the colors of the gaiji only (the images used for the characters missing from the fonts in Japanese publications) when `true`.
* `invertImages` inverts the colors of the images when `true`.

To get the same rendering as the previous filters:

```diff
-preferences.imageFilter = .darken
+preferences.darkenImages = 0.2
-preferences.imageFilter = .invert
+preferences.invertImages = true
```

The previous filters were applied only with the dark theme, while the new preferences are applied with any colors. To keep the previous behavior, set them only together with the colors of your dark theme.

#### Publisher styles

The `publisherStyles` preference is removed from `EPUBPreferences`.

The publisher styles are kept as long as the related preferences are unset. Preferences such as `textAlign`, `lineHeight`, or `wordSpacing` take effect as soon as they are set, so you can remove any toggle for the publisher styles from your user interface. To restore the publisher styles, reset these preferences to `nil`.

```diff
 let preferences = EPUBPreferences(
-    publisherStyles: false,
     textAlign: .justify
 )
```

#### Other preference changes

* The `typeScale` preference is removed from `EPUBPreferences`, without replacement.
* `ligatures` now applies to left-to-right languages too, instead of only right-to-left ones. The ligatures are rendered by default.
* `letterSpacing` now applies to CJK languages too, and `wordSpacing` to right-to-left languages.
* The suggested starting value of `lineHeight` is `1.5` instead of `1.2`, which is the default line height for Latin scripts.
* `letterSpacing` is no longer halved. It is now a length in multiples of the root font size (`rem`), sent as-is to Readium CSS. `1.0` is now `1rem` instead of `0.5rem`, matching the other Readium toolkits.

#### Bundled fonts

The toolkit no longer bundles the additional font families ([OpenDyslexic](https://opendyslexic.org/), [AccessibleDfA](https://github.com/Orange-OpenSource/font-accessible-dfa) and [iA Writer Duospace](https://github.com/iaolo/iA-Fonts)).

To keep offering some of them, add their font files to your app target and declare them in `EPUBNavigatorViewController.Configuration.fontFamilyDeclarations`.

```swift
extension FontFamily {
    static let openDyslexic: FontFamily = "OpenDyslexic"
}

let fonts = FileURL(url: Bundle.main.resourceURL!)!
let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: locator,
    config: .init(
        fontFamilyDeclarations: [
            CSSFontFamilyDeclaration(
                fontFamily: .openDyslexic,
                fontFaces: [
                    CSSFontFace(
                        file: fonts.appendingPath("OpenDyslexic-Regular.otf", isDirectory: false),
                        style: .normal, weight: .standard(.normal)
                    ),
                    CSSFontFace(
                        file: fonts.appendingPath("OpenDyslexic-Italic.otf", isDirectory: false),
                        style: .italic, weight: .standard(.normal)
                    ),
                    CSSFontFace(
                        file: fonts.appendingPath("OpenDyslexic-Bold.otf", isDirectory: false),
                        style: .normal, weight: .standard(.bold)
                    ),
                    CSSFontFace(
                        file: fonts.appendingPath("OpenDyslexic-BoldItalic.otf", isDirectory: false),
                        style: .italic, weight: .standard(.bold)
                    ),
                ]
            ).eraseToAnyHTMLFontFamilyDeclaration(),
        ]
    )
)
```

See [the EPUB fonts guide](Guides/Navigator/EPUB%20Fonts.md) for more details.

#### Saved preferences

When you map the `LegacyEPUBPreferences` saved with Readium 3.x to your model ([see above](#migrating-the-saved-preferences)), these are the equivalents of the removed preferences, to keep the rendering they had:

* `columnCount`: `.auto` becomes `nil`, `.one` and `.two` become `1` and `2`.
* `imageFilter`: with the dark theme, `.darken` becomes `darkenImages = 0.2` and `.invert` becomes `invertImages = true`. With another theme, drop the filter, as it was not applied.
* `theme`: `.dark` and `.sepia` become the colors listed [above](#themes), and `.light` leaves the colors unset. The `textColor` and `backgroundColor` saved along with the theme took precedence over its colors. `.dark` also inverted the gaiji (`invertGaiji = true`), unless `imageFilter` was `.darken`.
* `publisherStyles`: when `true`, drop the preferences it disabled (`hyphens`, `letterSpacing`, `ligatures`, `lineHeight`, `paragraphIndent`, `paragraphSpacing`, `textAlign` and `wordSpacing`), as they now apply as soon as they are set. When `false` or missing, keep them. If your app kept the default `EPUBDefaults.publisherStyles` (`true`), these preferences saved without an explicit `publisherStyles` were ignored and will now be applied.
* `letterSpacing`: divide the value by two, as it is [no longer halved](#other-preference-changes) by the navigator.
* `typeScale` has no equivalent.

The colors are packed RGB integers, which you can convert with `Color(rawValue:)`. The decoding is lenient: an invalid value drops only its preference, instead of failing to decode all of them.


### Content insets

The insets around the publication content are now computed by a `ContentInsetPolicy` given in the navigator configuration, [see the Navigator guide](Guides/Navigator/Navigator.md#content-insets). `VisualNavigatorDelegate.navigatorContentInset(_:)`, `EPUBNavigatorDelegate.navigator(_:contentInsetFor:)` and `EPUBNavigatorViewController.Configuration.contentInset` are removed.

> [!WARNING]
> Swift doesn't report the implementations of the removed delegate methods: they still compile, but the navigator doesn't call them anymore. Search your code for `navigatorContentInset` and `contentInsetFor:` and move them to a policy.

Replace the `contentInset` configuration with the `minimum` of the `clearingSystemBars(minimum:)` preset:

```diff
 let config = EPUBNavigatorViewController.Configuration(
-    contentInset: [
-        .compact: (top: 20, bottom: 20),
-        .regular: (top: 44, bottom: 44),
-    ]
+    reflowableContentInsetPolicy: .clearingSystemBars(minimum: [
+        .compact: (top: 20, bottom: 20),
+        .regular: (top: 44, bottom: 44),
+    ])
 )
```

Move the implementations of the delegate methods to the policies of the configuration: `reflowableContentInsetPolicy` and `fixedContentInsetPolicy` for the EPUB navigator, `contentInsetPolicy` for the PDF navigator. Extend a preset with `map(_:)` to keep its handling of the cutouts:

```diff
-func navigator(_ navigator: EPUBNavigatorViewController, contentInsetFor layout: EPUBLayout) -> UIEdgeInsets? {
-    guard layout == .reflowable else {
-        return nil
-    }
-    var insets = navigator.view.window?.safeAreaInsets ?? .zero
-    insets.bottom = max(insets.bottom, 80)
-    return insets
-}
+let config = EPUBNavigatorViewController.Configuration(
+    reflowableContentInsetPolicy: .clearingSystemBars().map { insets, _ in
+        var insets = insets
+        insets.bottom = max(insets.bottom, 80)
+        return insets
+    }
+)
```

On iPhone, the fixed layouts of the EPUB navigator and the PDF documents now only clear the cutouts along a whole edge, such as the notch or the Dynamic Island. From iOS 27.1, this replaces the whole safe area of the window. Before, the safe area is still cleared, except the status bar on iPhones with a Home button. To restore the previous insets:

```swift
let safeAreaOnIPhone = ContentInsetPolicy { context in
    guard let view = context.navigator.view, view.traitCollection.userInterfaceIdiom == .phone else {
        return .zero
    }
    return view.window?.safeAreaInsets ?? .zero
}

let epubConfig = EPUBNavigatorViewController.Configuration(
    fixedContentInsetPolicy: safeAreaOnIPhone
)
let pdfConfig = PDFNavigatorViewController.Configuration(
    contentInsetPolicy: safeAreaOnIPhone
)
```

### Migrating the LCP data from Readium 3.x

> [!NOTE]
> You can skip this section if your app never used the repositories of `ReadiumAdapterLCPSQLite`.

The SQLite repositories of `ReadiumAdapterLCPSQLite` were removed in 4.0. Without a migration, your users lose their passphrases and the registration status of their device.

`ReadiumAdapterLCPSQLite` is back as an optional module, which only contains a migrator for this data. It uses the SQLite library of the system and doesn't depend on `SQLite.swift` anymore.

1. Use the Keychain repositories with the `LCPService`:

    ```diff
    +let licenseRepository = LCPKeychainLicenseRepository()
    +let passphraseRepository = LCPKeychainPassphraseRepository()
    +
     let lcpService = LCPService(
         client: LCPClient(),
         deviceName: UIDevice.current.name,
    -    licenseRepository: try! LCPSQLiteLicenseRepository(),
    -    passphraseRepository: try! LCPSQLitePassphraseRepository(),
    +    licenseRepository: licenseRepository,
    +    passphraseRepository: passphraseRepository,
         assetRetriever: assetRetriever,
         httpClient: httpClient
     )
    ```

2. Keep the `ReadiumAdapterLCPSQLite` dependency in your project, or add it if you already removed it:
    * **Swift Package Manager:** Add the `ReadiumAdapterLCPSQLite` product to your target dependencies.
    * **CocoaPods:** Add `pod 'ReadiumAdapterLCPSQLite'` to your `Podfile`, with the same version as `ReadiumLCP`, and run `pod install`.

3. Run the migrator with the same repositories every time your app launches, **before opening any publication**. When a publication is opened first, its license is stored and the migrator then skips it.

    ```swift
    import ReadiumAdapterLCPSQLite
    import ReadiumLCP

    let migrator = LCPSQLiteMigrator(
        licenseRepository: licenseRepository,
        passphraseRepository: passphraseRepository
    )

    do {
        let result = try await migrator.migrate()
        if !result.isSuccess {
            // Some rows could not be migrated. The database is kept, to try
            // again at the next launch.
            print("Failed to migrate \(result.licenses.failed) licenses and \(result.passphrases.failed) passphrases")
        }
    } catch {
        // The database could not be read. Nothing was migrated, and the file is
        // left untouched.
        print("Failed to read the legacy LCP database: \(error)")
    }
    ```

- The migrator does nothing when there is no legacy database.
- The items already in the repositories are never overwritten.
- The legacy database is deleted when no row failed to migrate.

#### Migrating to custom repositories

The migrator also works with your own repositories:

- A `LCPPassphraseRepository` doesn't need any change.
- A `LCPLicenseRepository` must also conform to `LCPLicenseRightsImporter`, because Readium 3.x didn't save the license documents. Your repository must be able to store a license without its document, which is added by `addLicense()` when the user opens the publication.

```swift
import ReadiumAdapterLCPSQLite
import ReadiumLCP

extension CustomLicenseRepository: LCPLicenseRightsImporter {
    func importLicenseRights(
        for licenseID: LicenseDocument.ID,
        rights: LCPConsumableUserRights,
        registered: Bool
    ) async throws -> Bool {
        // Never overwrite an existing license.
        guard try await !database.hasLicense(id: licenseID) else {
            return false
        }

        try await database.insertLicense(
            id: licenseID,
            document: nil,
            printsLeft: rights.print,
            copiesLeft: rights.copy,
            registered: registered
        )
        return true
    }
}
```

> [!IMPORTANT]
> When `addLicense()` is called for an imported license, it must add the document without overwriting the rights and the registration status.

#### Removing the migrator

Remove the `ReadiumAdapterLCPSQLite` dependency when you no longer support upgrading from a version of your app using the SQLite repositories.

### Supported LCP profiles in `LCPClient`

`LCPClient.getSupportedLCPProfileURIs()`, introduced in 3.11.0, no longer has a default implementation. If your `LCPClient` facade doesn't implement it yet, forward the call to `R2LCPClient`:

```diff
 class LCPClient: ReadiumLCP.LCPClient {
     // ...
+
+    func getSupportedLCPProfileURIs() -> [String] {
+        R2LCPClient.getSupportedLCPProfileURIs() ?? []
+    }
 }
```

## 4.0.0-alpha.3

### Resource loading errors

`NavigatorDelegate.navigator(_:didFailToLoadResourceAt:withError:)` now takes an `AnyURL` instead of a `RelativeURL`.

⚠️ An implementation using the previous signature still compiles, but is no longer called. Update the type of the `href` parameter:

```diff
-func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: RelativeURL, withError error: ReadError) {
+func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: AnyURL, withError error: ReadError) {
```

### Percent-encoded locator fragments

The fragments of a `Locator` are now percent-encoded, like the fragment of a URL. A fragment can be structured, for example `t=10&track=a%26b`, and decoding it as a whole loses the difference between a delimiter and its encoded form.

`Locator.Locations.fragments` is therefore an array of `URLFragment` instead of `String`:

```diff
 // Reading a fragment as a string, such as an HTML ID.
-let id = locator.locations.fragments.first
+let id = locator.locations.fragments.first?.percentDecoded
```

There is nothing to migrate for the locators you stored, the JSON written by previous versions is still readable. However, a locator saved by this version may hold a fragment that an older version of your app reads as is, without decoding it. Only the fragments with non-ASCII or reserved characters are concerned,  which older versions of the Readium toolkit did not produce anyways.

### Audio Navigator

#### End of the publication

The `AudioNavigator` now reports the end of the publication with the new `MediaPlaybackState.ended`, when the playback reaches the end of the last resource by playing or seeking up to it. The player is paused, and `play()` restarts from the beginning of the publication.

* Checks such as `state != .paused` are now true once the playback ended. To choose between a play and a pause button, use the new `MediaPlaybackState.playsWhenReady` instead.
* `AudioNavigatorDelegate.navigator(_:shouldPlayNextResource:)` is no longer called after the last resource, as there is no next resource to play. If you relied on it to detect the end of the publication, observe the playback state instead.

```swift
// Before
func navigator(_ navigator: AudioNavigator, shouldPlayNextResource info: MediaPlaybackInfo) -> Bool {
    if info.resourceIndex == navigator.readingOrder.count - 1 {
        didReachEndOfPublication()
    }
    return true
}

// After
func navigator(_ navigator: AudioNavigator, playbackDidChange info: MediaPlaybackInfo) {
    if info.state == .ended {
        didReachEndOfPublication()
    }
}
```

See the [Audiobook guide](Guides/Navigator/Audiobook.md#observing-the-playback) to learn how to observe and control the playback.

#### Skipping across resources

`AudioNavigator.seek(by:)` now moves over to the previous or next resources when skipping past the start or the end of the current one. It used to stop at its bounds. If your app switched to the adjacent resource itself, for example in its skip buttons, you can remove this code:

```diff
-if time + 30 > duration {
-    await navigator.goForward()
-} else {
-    await navigator.seek(by: 30)
-}
+await navigator.seek(by: 30)
```

To stay in the current resource, use `seek(to:)` with a time between its bounds.

#### Audio session changes

##### Custom `AudioSessionManaging` implementations

The audio session is now activated off the main thread, as it can block for a noticeable time.

* `start(with:isPlaying:)` is now `async`. Return only once the audio session is ready to play, as callers start their engine right after.
* `AudioSessionToken` is removed. `end(with:)` takes the `AudioSessionUser` instead. It may be called from the user's `deinit`, so don't retain the user or capture it in a `Task`.

##### Handling audio interruptions in a custom `AudioSessionUser`

`AudioSessionUser.play()` is removed. The `AudioSession` used to call it when an interruption (e.g. a phone call) ended, even if the playback was paused before the interruption. Conformers now implement two hooks and decide themselves whether to resume:

* `audioSessionInterruptionDidBegin()` is called when the interruption begins. Pause the playback if your engine doesn't pause on its own (`AVPlayer` does), and remember whether this interruption paused it.
* `audioSessionInterruptionDidEnd(shouldResume:)` is called when it ends. Resume only if `shouldResume` is set and the interruption paused the playback. Forget the paused state in any case, and when the user pauses during the interruption (e.g. with Siri).

### Audio metadata

`AudioParser` now reads the tags of each audio file with an `AudioMetadataReader`. See the [Audiobook guide](Guides/Navigator/Audiobook.md#metadata-of-audio-files) to learn what is read and how to customize it.

* `AudioPublicationManifestAugmentor`, `AudioPublicationAugmentedManifest` and `AVAudioPublicationManifestAugmentor` are removed. Implement an `AudioMetadataReader` instead, which returns the metadata of one audio file.
* The metadata of an audio publication without a manifest is mapped from the tags with new rules. If you store the metadata of your publications, some values differ the next time a publication is opened. For example, the title is now the album, the album artists are the authors and no longer the illustrators, and the table of contents holds the chapters of the audio files.

### Now Playing chapter number

`NowPlayingInfo.Media.chapterNumber` moved to `NowPlayingInfo.Playback.chapterNumber`. Setting a different `NowPlayingInfo.media` resets the `playback`, so updating the chapter number on the `media` used to discard the playback info (duration, elapsed time and rate).

```swift
// Before
nowPlaying.playback = NowPlayingInfo.Playback(duration: duration, elapsedTime: time, rate: rate)
nowPlaying.media?.chapterNumber = chapterNumber

// After
nowPlaying.playback = NowPlayingInfo.Playback(chapterNumber: chapterNumber, duration: duration, elapsedTime: time, rate: rate)
```

For the same reason, we recommend setting the `media` once all its metadata is available, including the artwork, instead of updating it afterwards.

### Text-to-speech voices

`PublicationSpeechSynthesizer.Configuration.voiceIdentifier` is replaced by `voices`, which selects a voice per language. A voice is identified by a `TTSVoice.ID` instead of a `String`.

The voice used to apply to every utterance, whatever its language. It now only speaks the utterances of its language, and the other ones are spoken with the best voice of their language. To restore a voice identifier stored with the previous version, key it by the primary language of the voice so that it applies to all its regions:

```swift
// Before
synthesizer.config.voiceIdentifier = storedIdentifier

// After
if let voice = synthesizer.voice(withID: TTSVoice.ID(storedIdentifier)) {
    synthesizer.config.voices[voice.language.primaryLanguage] = voice.id
}
```

See the [TTS guide](Guides/TTS.md#voice) to learn how the voice of an utterance is selected.


## 4.0.0-alpha.2

### EPUB bitmap fallbacks are no longer swapped in the reading order

When an EPUB spine item declares a bitmap fallback (e.g. a JPEG image for an XHTML resource), the parser used to replace the spine item with its fallback. The spine item now stays in the reading order, and the bitmap is available in its `alternates`.

This changes the resources rendered by the EPUB navigator and the `href` of the locations it reports. Locations saved with the previous version are still restored by the EPUB navigator, but if you store or compare `href`s on your side (e.g. for bookmarks or highlights), expect them to point to the spine items instead of their fallbacks.

To keep rendering the bitmaps like before, set `preferredResourceVariant` in the EPUB navigator configuration:

```swift
let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: locator,
    config: EPUBNavigatorViewController.Configuration(
        preferredResourceVariant: .image
    )
)
```

The reported `href`s then point to the bitmaps, like the locations saved with the previous version. As they are not in `publication.readingOrder` anymore, use `navigator.readingOrder` to look them up.


## 4.0.0-alpha.1

### Swift 6 and strict concurrency

The toolkit is now built with the Swift 6 language mode and strict concurrency checking. Building requires Xcode 26 (Swift 6.2 toolchain) or later. Your app does not need to adopt the Swift 6 language mode itself, but some APIs changed shape.

#### Core types are `Sendable`

`Publication`, `Manifest`, `Link`, `Locator`, `Resource`, `Container` and most other Shared models are now `Sendable` and can safely cross concurrency domains.

If you implement custom `Resource`, `Container`, `HTTPClient` or `PublicationService` types, they must now conform to `Sendable`:

* For stateless types, add the conformance – structs of `Sendable` values get it for free.
* For types holding mutable state (file handles, caches...), we recommend converting the class to an `actor`, as the toolkit does for its own resources (e.g. `FileResource`).

Custom `Resource` implementations should also cooperate with task cancellation in `stream()`: check `Task.isCancelled` between chunks – at minimum when entering the method – and fail with `ReadError.cancelled`.

#### OPDS models are now structs

`Feed`, `Group`, `Facet` and `OpdsMetadata` were classes and are now `Sendable` structs. They have value semantics: assigning one to a variable, passing it to a function or capturing it in a closure makes a copy instead of sharing a reference. If your OPDS layer depended on references, it needs to be updated.

#### Navigators are isolated to the main actor

The `Navigator` and `VisualNavigator` protocols – and their delegates such as `NavigatorDelegate` – are now `@MainActor`. In practice:

* Call navigator APIs from the main actor (which you most likely already do, as they drive UIKit views).
* Conformances to the delegate protocols must be main-actor-isolated. If your delegate is a `UIViewController`, nothing changes. Otherwise, annotate the type with `@MainActor`.

```diff
-final class ReaderCoordinator: NavigatorDelegate {
+@MainActor final class ReaderCoordinator: NavigatorDelegate {
```

#### Navigator Pointer identifiers are `Sendable`

To keep input events `Sendable` and type-safe, the pointer identifiers are no longer type-erased as `AnyHashable`. This only matters if you implement a custom `InputObserving`, in which case switch to the concrete types:

* `Pointer.id`, `TouchPointer.id` and `MousePointer.id` are now `PointerId`.
* `InputObservableToken.id` is now a `UUID`.

#### Updated `stream(...)` signature for custom `HTTPClient`

If you provide your own `HTTPClient` implementation, the `stream(...)` method changed shape. Its closures are now `@Sendable` for strict concurrency, and it gained an `onReceiveResponse` callback, invoked once the response headers arrive so you can inspect them and cancel early (e.g. on an unexpected status) before the body is consumed:

```diff
 func stream(
-    request: HTTPRequestConvertible,
-    consume: @escaping (_ chunk: Data, _ progress: Double?) -> HTTPResult<Void>
+    _ request: HTTPRequestConvertible,
+    onReceiveResponse: (@Sendable (HTTPResponse) async -> HTTPResult<Void>)?,
+    consume: @Sendable (_ chunk: Data, _ progress: Double?) -> HTTPResult<Void>
 ) async -> HTTPResult<HTTPResponse>
```

Watch out for one behavior change in your implementation: `HTTPStatus.isSuccess` is now `true` only for `2xx` codes – `3xx` redirects no longer count as a success as they are supposed to be handled by the `HTTPClient` implementation before being returned to the caller.

#### Async APIs run on the caller's actor

The toolkit adopts the [`NonisolatedNonsendingByDefault`](https://docs.swift.org/compiler/documentation/diagnostics/nonisolated-nonsending-by-default/) upcoming feature ([SE-0461](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md)), which will become the language default. Its `async` APIs now run on the calling actor instead of hopping to a background thread, except for CPU-heavy operations (decryption, parsing, search...) which are marked `@concurrent` and stay off your actor.

You usually don't need to change anything. But if you implement a custom `Resource`, `HTTPClient` or search algorithm as a plain class or struct (not an actor), consider annotating CPU-heavy `async` methods with `@concurrent` so they don't block the main actor when called from UI code.

### Internal helpers are no longer public

The `ReadiumInternal` package was removed and its utilities are now internal to `ReadiumShared`. In the process, many small helpers and extensions on standard types (`Array`, `String`, `URL`, `Result`, `Task`...) stopped being visible to your app. They were implementation details of the toolkit and were never meant to be part of Readium's public API, but they leaked through it.

There is no replacement for them. For each one you were using, either copy the original implementation into your own codebase or find an alternate solution.

### Readium LCP

#### Removal of the SQLite repositories

The SQLite repositories of `ReadiumAdapterLCPSQLite` have been removed. If your app used them, [migrate their data to the Keychain](#migrating-the-lcp-data-from-readium-3x) to not lose the passphrases and rights of your users. The migrator is not available in the 4.0.0-alpha.1 to 4.0.0-alpha.3 versions.

#### Required `deviceName` in `LCPService`

`LCPService.init` now requires an explicit `deviceName`. We recommend passing `UIDevice.current.name`:

```diff
 let lcpService = LCPService(
     client: LCPClient(),
+    deviceName: UIDevice.current.name,
     ...
 )
```

> [!NOTE]
> Since iOS 16, `UIDevice.current.name` returns a generic name (e.g. "iPhone") unless the `com.apple.developer.device-information.user-assigned-device-name` entitlement is added to your app.

#### Removal of the `sender` parameter from the LCP authentication APIs

The `sender` parameter used to give UX context (e.g. the host `UIViewController`) when presenting an LCP passphrase dialog has been removed from `PublicationOpener.open(...)`, `LCPService.retrieveLicense(...)` and `LCPAuthenticating.retrievePassphrase(...)`. 

If you use the SwiftUI `LCPDialog`, just remove the `sender` argument from your calls.

But if you use the UIKit `LCPDialogAuthentication`, you need to provide a `LCPDialogAuthenticationDelegate` instead:

```diff
-let authentication = LCPDialogAuthentication()
+let dialogPresenter = LCPDialogPresenter()
+let authentication = LCPDialogAuthentication(delegate: dialogPresenter)
```

```swift
@MainActor
final class LCPDialogPresenter: LCPDialogAuthenticationDelegate {
    func lcpDialogAuthentication(
        _ authentication: LCPDialogAuthentication,
        present dialogViewController: UIViewController
    ) {
        hostViewController.present(dialogViewController, animated: true)
    }
}
```

Then drop the `sender` argument from your calls:

```diff
 let result = await publicationOpener.open(
     asset: asset,
-    allowUserInteraction: true,
-    sender: hostViewController
+    allowUserInteraction: true
 )
```

#### New `updateUserRights` signature in `LCPLicenseRepository`

If you implement a custom `LCPLicenseRepository`, `updateUserRights` changed shape. It is now `async` and `throws`, and it is generic so it can return a value computed while the rights are locked – for example, whether a copy or print request fit within the remaining budget. Update your implementation to match:

```swift
func updateUserRights<T: Sendable>(
    for id: LicenseDocument.ID,
    with changes: @Sendable (inout LCPConsumableUserRights) throws -> T
) async throws -> T
```


## 3.9.0

### Storing the `DirectionalNavigationAdapter`

The navigator doesn't retain the `DirectionalNavigationAdapter` anymore. If you don't store it, it is deallocated immediately and the edge taps and arrow keys no longer turn the pages, without any compiler warning.

```diff
-DirectionalNavigationAdapter().bind(to: navigator)
+// Property of your view controller.
+private let directionalNavigationAdapter = DirectionalNavigationAdapter()
+
+directionalNavigationAdapter.bind(to: navigator)
```

### Removing the HTTP Server from the PDF Navigator

The PDF navigator no longer requires an HTTP server. The `httpServer` parameter of `PDFNavigatorViewController` is now deprecated and can be removed:

```diff
 let navigator = try PDFNavigatorViewController(
     publication: publication,
     initialLocation: lastReadLocation,
-    httpServer: GCDHTTPServer.shared
 )
```

> [!NOTE]
> This was the last Readium component using the `ReadiumAdapterGCDWebServer` package. You can remove this dependency from your project.

### Deprecated Viewport Method in `EPUBNavigatorDelegate`

The following delegate method was removed from `EPUBNavigatorDelegate`.

```swift
func navigator(_ navigator: EPUBNavigatorViewController, viewportDidChange viewport: NavigatorViewport?)
```

The protocol now only inherits from `ViewportObservingNavigatorDelegate` the generic version:

```swift
func navigator(_ navigator: any ViewportObservingNavigator, viewportDidChange viewport: NavigatorViewport?)
```

If your delegate implementation used the concrete `EPUBNavigatorViewController` signature, it will no longer be called. Update your delegate to implement the generic method instead.

### Migrating to `JSONValue` for JSON Parsing

The toolkit now uses a type-safe `JSONValue` enum instead of `Any` (typically `[String: Any]`) for all JSON data.

#### Updating Raw JSON Property Access

Properties that previously returned `[String: Any]` now return `[String: JSONValue]`. Replace `as?` casts with the typed accessors:

```diff
-let customProperty = metadata.otherMetadata["custom"] as? String
+let customProperty = metadata.otherMetadata["custom"]?.string
```

#### Renamed `json` Serialization Properties

The `json` property (returning `Any` or `[String: Any]`) has been renamed on all public types:

* Types serializing as a JSON object now expose `var jsonObject: [String: JSONValue]`.
* Types serializing as an arbitrary JSON value now expose `var jsonValue: JSONValue`.

```diff
-let dict = locator.json
+let dict = locator.jsonObject
```

The free functions `serializeJSONString` and `serializeJSONData` have been replaced by methods on any `JSONValueEncodable` value:

```diff
-let string = locator.jsonString
+let string = locator.jsonString()

-let string = serializeJSONString(locator.json)
+let string = locator.jsonString()

-let data = serializeJSONData(locator.json)
+let data = locator.jsonData()
```

## 3.8.0

### Removing the HTTP Server from the EPUB Navigator

The EPUB navigator no longer requires an HTTP server. Publication resources are now served directly to the web views using a custom URL scheme handler.

Remove the `httpServer` parameter when creating an `EPUBNavigatorViewController`:

```diff
 let navigator = try EPUBNavigatorViewController(
     publication: publication,
     initialLocation: lastReadLocation,
-    httpServer: GCDHTTPServer.shared
 )
```

> [!NOTE]
> The PDF navigator still requires an HTTP server. If you are not using the PDF navigator, you can remove the `ReadiumAdapterGCDWebServer` dependency from your project.

### Migrating LCP Repositories from SQLite to the Keychain

> [!NOTE]
> These instructions are for the versions 3.8 to 3.11. If you are upgrading straight to 4.0, [follow these ones instead](#migrating-the-lcp-data-from-readium-3x).

The `ReadiumAdapterLCPSQLite` module is now deprecated. `ReadiumLCP` provides built-in Keychain-based repositories that are more secure, persist across app reinstalls, and optionally synchronize across devices via iCloud Keychain.

#### Updating the `LCPService` initialization

Replace the SQLite repositories with their Keychain equivalents:

```diff
-import ReadiumAdapterLCPSQLite
 import ReadiumLCP

 let lcpService = LCPService(
     client: LCPClient(),
-    licenseRepository: try! LCPSQLiteLicenseRepository(),
-    passphraseRepository: try! LCPSQLitePassphraseRepository(),
+    licenseRepository: LCPKeychainLicenseRepository(),
+    passphraseRepository: LCPKeychainPassphraseRepository(),
     assetRetriever: assetRetriever,
     httpClient: httpClient
 )
```

Then remove `ReadiumAdapterLCPSQLite` from your project dependencies:

* **Swift Package Manager:** Remove the `ReadiumAdapterLCPSQLite` product from your target dependencies.
* **Carthage:** Remove `ReadiumAdapterLCPSQLite.xcframework` and `SQLite.xcframework` from your project.
* **CocoaPods:** Remove `pod 'ReadiumAdapterLCPSQLite'` from your `Podfile` and run `pod install`.

#### Migrating existing data

If your app already stores LCP data in the SQLite database, you can migrate it to the Keychain using the built-in migration helpers. Run this migration once, for example during an app update:

```swift
import ReadiumAdapterLCPSQLite
import ReadiumLCP

let keychainLicenseRepository = LCPKeychainLicenseRepository()
let keychainPassphraseRepository = LCPKeychainPassphraseRepository()

let sqliteLicenseRepository = try LCPSQLiteLicenseRepository()
let sqlitePassphraseRepository = try LCPSQLitePassphraseRepository()

try await sqliteLicenseRepository.migrate(to: keychainLicenseRepository)
try await sqlitePassphraseRepository.migrate(to: keychainPassphraseRepository)
```


## 3.7.0

### LCP Dialog Localization Keys

The LCP dialog localization string keys have been renamed to align with the [thorium-locales](https://github.com/edrlab/thorium-locales/) repository. Contributions are welcome on [Weblate](https://hosted.weblate.org/projects/thorium-reader/readium-lcp/).

If you overrode any of these strings in your app's `Localizable.strings`, you must update them to use the new keys:

| Old Key                                       | New Key                                         |
|-----------------------------------------------|-------------------------------------------------|
| `ReadiumLCP.dialog.cancel`                    | `readium.lcp.dialog.actions.cancel`             |
| `ReadiumLCP.dialog.continue`                  | `readium.lcp.dialog.actions.continue`           |
| `ReadiumLCP.dialog.forgotYourPassphrase`      | `readium.lcp.dialog.actions.recoverPassphrase`  |
| `ReadiumLCP.dialog.hint`                      | `readium.lcp.dialog.passphrase.hint`            |
| `ReadiumLCP.dialog.header`                    | `readium.lcp.dialog.message`                    |
| `ReadiumLCP.dialog.details.title`             | `readium.lcp.dialog.info.title`                 |
| `ReadiumLCP.dialog.details.body`              | `readium.lcp.dialog.info.body`                  |
| `ReadiumLCP.dialog.details.more`              | `readium.lcp.dialog.info.more`                  |
| `ReadiumLCP.dialog.error.incorrectPassphrase` | `readium.lcp.dialog.errors.incorrectPassphrase` |
| `ReadiumLCP.dialog.title`                     | `readium.lcp.dialog.title`                      |
| `ReadiumLCP.dialog.passphrase.placeholder`    | `readium.lcp.dialog.passphrase.placeholder`     |

The following legacy strings from the old UIKit-based dialog have been removed entirely:

* `ReadiumLCP.dialog.prompt.message1`
* `ReadiumLCP.dialog.prompt.message2`
* `ReadiumLCP.dialog.reason.passphraseNotFound`
* `ReadiumLCP.dialog.reason.invalidPassphrase`
* `ReadiumLCP.dialog.prompt.forgotPassphrase`
* `ReadiumLCP.dialog.prompt.support`
* `ReadiumLCP.dialog.prompt.continue`
* `ReadiumLCP.dialog.prompt.passphrase`
* `ReadiumLCP.dialog.support`
* `ReadiumLCP.dialog.support.website`
* `ReadiumLCP.dialog.support.phone`
* `ReadiumLCP.dialog.support.mail`


## 3.3.0

### New Input API

A new `InputObserving` API has been added to enable more flexible gesture recognition and support for mouse pointers. [See the dedicated user guide](Guides/Navigator/Input.md).

The `DirectionalNavigationAdapter` was also updated to use this new API, and is easier to use.

To migrate the old API, remove the old `VisualNavigatorDelegate` callbacks, for example:

```diff
-func navigator(_ navigator: VisualNavigator, didTapAt point: CGPoint) {
-    Task {
-        // Turn pages when tapping the edge of the screen.
-        guard await !DirectionalNavigationAdapter(navigator: navigator).didTap(at: point) else {
-            return
-        }
-        // clear a current search highlight
-        if let decorator = self.navigator as? DecorableNavigator {
-            decorator.apply(decorations: [], in: "search")
-        }
-
-        toggleNavigationBar()
-    }
-}
-
-func navigator(_ navigator: VisualNavigator, didPressKey event: KeyEvent) {
-    Task {
-        // Turn pages when pressing the arrow keys.
-        await DirectionalNavigationAdapter(navigator: navigator).didPressKey(event: event)
-    }
-}
```

Instead, setup your observers after initializing the navigator. Return `true` if you want to stop the propagation of a particular event to the next observers.

```swift
/// This adapter will automatically turn pages when the user taps the
/// screen edges or press arrow keys.
///
/// Bind it to the navigator before adding your own observers to prevent
/// triggering your actions when turning pages.
directionalNavigationAdapter = DirectionalNavigationAdapter()
directionalNavigationAdapter.bind(to: navigator)

// Clear the current search highlight on tap.
navigator.addObserver(.tap { [weak self] _ in
    guard
        let searchViewModel = self?.searchViewModel,
        searchViewModel.selectedLocator != nil
    else {
        return false
    }

    searchViewModel.selectedLocator = nil
    return true
})

// Toggle the navigation bar on tap, if nothing else took precedence.
navigator.addObserver(.tap { [weak self] _ in
    self?.toggleNavigationBar()
    return true
})
```

## 3.1.0

### Bringing back Minizip

Minizip was removed in version 3.0.0 and replaced by ZIPFoundation. Until the ZIPFoundation implementation is thoroughly tested, we have reintroduced Minizip as a dependency in version 3.1.0.

If you use Carthage, add `Minizip.xcframework` back to your dependencies. No changes are required when using Swift Package Manager or CocoaPods.


## 3.0.0

> [!IMPORTANT]
> If you upgrade from an `alpha` or `beta` version of 3.0.0, please refer to the [3.0.0-beta.2 migration guide](https://github.com/readium/swift-toolkit/blob/3.0.0-beta.2/docs/Migration%20Guide.md) instead.

### R2 prefix dropped

The `R2` prefix is now deprecated. The `R2Shared`, `R2Streamer` and `R2Navigator` packages were renamed as `ReadiumShared`, `ReadiumStreamer` and `ReadiumNavigator`.

You will need to update your imports, as well as the dependencies you include in your project:

* Swift Package Manager: There's nothing to do.
* Carthage:
    * Update the Carthage dependencies and make sure the new `ReadiumShared.xcframework`, `ReadiumStreamer.xcframework` and `ReadiumNavigator.xcframework` were built.
    * Replace the old frameworks with the new ones in your project.
* CocoaPods:
    * Update the `pod` statements to reflect the new names of `ReadiumShared`, `ReadiumStreamer` and `ReadiumNavigator`.

### Dependency managers

#### CocoaPods Specs repository

All the libraries are now available on a dedicated [Readium CocoaPods Specs repository](https://github.com/readium/podspecs). To use it, add the following statements at the top of your `Podfile`:

```
source 'https://github.com/readium/podspecs'
source 'https://cdn.cocoapods.org/'
```

Then, you can reference the Readium libraries as any other CocoaPods dependency, without specifying the full URL to the `Podspec` file.

```
pod 'ReadiumShared', '~> 3.0.0'
pod 'ReadiumStreamer', '~> 3.0.0'
pod 'ReadiumNavigator', '~> 3.0.0'
pod 'ReadiumOPDS', '~> 3.0.0'
pod 'ReadiumLCP', '~> 3.0.0'
```

Don't forget to remove the statements for some internal dependencies that are now referenced automatically:

```diff
-pod 'ReadiumInternal', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/VERSION/Support/CocoaPods/ReadiumInternal.podspec'
-pod 'ReadiumGCDWebServer', podspec: 'https://raw.githubusercontent.com/readium/GCDWebServer/4.0.0/GCDWebServer.podspec'
-pod 'Fuzi', podspec: 'https://raw.githubusercontent.com/readium/Fuzi/refs/heads/master/Fuzi.podspec'
```

Finally, run `pod install --repo-update`.

#### ZIPFoundation replaces Minizip

The default `ZIPArchiveOpener` is now using ZIPFoundation instead of Minizip, with improved performances when reading ranges of `stored` ZIP entries.

If you use Carthage, remove `Minizip.xcframework` from your dependencies and add `ReadiumZIPFoundation.xcframework` instead. No changes are needed when using Swift Package Manager or CocoaPods.

⚠️ When upgrading to 3.1.0 instead of 3.0.0, keep `Minizip.xcframework in your Carthage dependencies.

### Migration of HREFs and Locators (bookmarks, annotations, etc.)

 > [!CAUTION]
 > This requires a database migration in your application, if you were persisting `Locator` objects.

 In Readium v2.x, a `Link` or `Locator`'s `href` could be either:

 * a valid absolute URL for a streamed publication, e.g. `https://domain.com/isbn/dir/my%20chapter.html`,
 * a percent-decoded path for a local archive such as an EPUB, e.g. `/dir/my chapter.html`.
     * Note that it was relative to the root of the archive (`/`).

 To improve the interoperability with other Readium toolkits (in particular the Readium Web Toolkits, which only work in a streaming context) **Readium v3 now generates and expects valid URLs** for `Locator` and `Link`'s `href`.

 * `https://domain.com/isbn/dir/my%20chapter.html` is left unchanged, as it was already a valid URL.
 * `/dir/my chapter.html` becomes the relative URL path `dir/my%20chapter.html`
     * We dropped the `/` prefix to avoid issues when resolving to a base URL.
     * Special characters are percent-encoded.

 **You must migrate the HREFs or Locators stored in your database** when upgrading to Readium 3. To assist you, two helpers are provided: `AnyURL(legacyHREF:)` and `Locator(legacyJSONString:)`.

 Here's an example of a [GRDB migration](https://swiftpackageindex.com/groue/grdb.swift/master/documentation/grdb/migrations) that can serve as inspiration:

 ```swift
 migrator.registerMigration("normalizeHREFs") { db in
    let normalizedRows: [(id: Int, href: String, locator: String)] =
        try Row.fetchAll(db, sql: "SELECT id, href, locator FROM bookmarks")
            .compactMap { row in
                guard
                    let normalizedHREF = AnyURL(legacyHREF: row["href"])?.string,
                    let normalizedLocator = try Locator(legacyJSONString: row["locator"])?.jsonString
                else {
                    return nil
                }
                return (row["id"], normalizedHREF, normalizedLocator)
            }
            
    let updateStmt = try db.makeStatement(sql: "UPDATE bookmarks SET href = :href, locator = :locator WHERE id = :id")
    for (id, href, locator) in normalizedRows {
        try updateStmt.execute(arguments: [
            "id": id,
            "href": href
            "locator": locator
        ])
    }
}
```

### Error management

The error hierarchy returned by the Readium APIs has been revamped and simplified. They are no longer `LocalizedError` instances, so you must provide your own user-friendly error messages. Refer to the `Readium.swift` file in the Test App for an example.

### Opening a `Publication`

The `Streamer` object has been deprecated in favor of components with smaller responsibilities:

* `AssetRetriever` grants access to the content of an asset located at a given URL, such as a publication package, manifest, or LCP license
* `PublicationOpener` uses a publication parser and a set of content protections to create a `Publication` object from an `Asset`.

[See the user guide for a detailed explanation on how to use these new APIs](Guides/Open%20Publication.md).

### Typed URLs

The toolkit now includes a new set of URL types (`RelativeURL`, `AbsoluteURL`, `FileURL`, `HTTPURL`, etc.). These new types ensure that you only pass URLs supported by our APIs.

You can create an instance of such `URL` from its string representation:

```swift
FileURL(string: "file:///path/to%20a%20file")
FileURL(path: "/path/to a file")
HTTPURL(string: "https://domain.com/file")
```

Or convert an existing Foundation `URL`:

```swift
let url: URL
url.fileURL
url.httpURL
```

### Sniffing a `Format`

`MediaType` no longer has static helpers for sniffing it from a file or URL. Instead, you can use an `AssetRetriever` to retrieve the format of a file.

```swift
let assetRetriever = AssetRetriever(httpClient: DefaultHTTPClient())

switch await assetRetriever.sniffFormat(of: FileURL(string: ...)) {
case .success(let format):
    print("Sniffed media type: \(format.mediaType)")
case .failure(let error):
    // Failed to access the asset or recognize its format
}
```

The `MediaType` struct has been simplified. It now only holds the actual media type string. The name has been removed, and the file extension has been moved to `Format`.

### Navigator

All the navigator `go` APIs are now asynchronous and take an `options` argument instead of the `animated` boolean.

```diff
-navigator.go(to: locator, animated: true, completion: { }
+await navigator.go(to: locator, options: NavigatorGoOptions(animated: true))
```

### Readium LCP

#### Readium LCP SQLite adapter

The Readium LCP persistence layer was extracted to allow applications to provide their own implementations. The previous implementation is now part of a new package, `ReadiumAdapterLCPSQLite`, which you need to use to maintain the same behavior as before.

To use `ReadiumAdapterLCPSQLite`, you must update your imports and the dependencies included in your project:

* Swift Package Manager:
    * Add the `ReadiumAdapterLCPSQLite` package to your project dependencies.
* Carthage:
    * Update the Carthage dependencies and make sure the new `ReadiumAdapterLCPSQLite.xcframework` was built.
    * Add this new framework to your project dependencies.
* CocoaPods:
    * Update the `pod` statements in your `Podfile` with the following, before running `pod install`:
        ```
        pod 'ReadiumAdapterLCPSQLite', '~> 3.0.0'
        ```
Then, provide the adapters when initializing the `LCPService`.

```swift
import ReadiumAdapterLCPSQLite
import ReadiumLCP

let lcpService = LCPService(
    client: LCPClient(),
    licenseRepository: LCPSQLiteLicenseRepository(),
    passphraseRepository: LCPSQLitePassphraseRepository(),
    httpClient: DefaultHTTPClient()
)
```

#### Introducing `LicenseDocumentSource`

The LCP APIs now accept a `LicenseDocumentSource` enum instead of a URL to an LCPL file. This approach is more flexible, as it doesn't require the LCPL file to be stored on the file system.

```diff
-lcpService.acquirePublication(from: url) { ... }
+await lcpService.acquirePublication(from: .file(FileURL(url: url)))
```


## 2.7.0

### `AudioNavigator` is now stable

`AudioNavigator` is now stable. Follow the deprecation errors to automatically rename the types.

All the setting properties (e.g. `navigator.rate`) are now in `navigator.settings`.

### GCDWebServer was renamed

To avoid [name collision with GCDWebServer](https://github.com/readium/swift-toolkit/issues/402), we renamed [our fork](https://github.com/readium/gcdwebserver) to `ReadiumGCDWebServer`. You will need to update your project to replace the old dependency:

* Swift Package Manager: There's nothing to do.
* Carthage:
    * Update the Carthage dependencies and make sure the new `ReadiumGCDWebServer.xcframework` was built.
    * Replace `GCDWebServer.xcframework` with `ReadiumGCDWebServer.xcframework` in your project.
* CocoaPods:
    * Replace the `pod 'GCDWebServer'` statement in your `Podfile` with the following, before running `pod install`.
        ```
        pod 'ReadiumGCDWebServer', podspec: 'https://raw.githubusercontent.com/readium/GCDWebServer/4.0.0/GCDWebServer.podspec'
        ```


## 2.5.0

In the following migration steps, only the `ReadiumInternal` one is mandatory with 2.5.0.

### New package: `ReadiumInternal`

A new Readium package was added to host the private internal utilities used by the other Readium modules. You will need to update your project to include it.

* Swift Package Manager: There's nothing to do.
* Carthage:
    * Update the Carthage dependencies and make sure the new `ReadiumInternal.xcframework` was built.
    * Add `ReadiumInternal.xcframework` to your project like any other Carthage dependency.
* CocoaPods:
    * Add the following statement to your `Podfile`, then run `pod install`:
    ```
    pod 'ReadiumInternal', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.5.0/Support/CocoaPods/ReadiumInternal.podspec'
    ```

> [!CAUTION]
> It is not recommended to use any API from `ReadiumInternal` directly in your application. No compatibility guarantee is made between two versions.

### Migrating the HTTP server

> [!IMPORTANT]
> Migrating to the new Preferences API (see below) is required for the user settings to work with the new HTTP server.

The Streamer's `PublicationServer` is now deprecated and you don't need to manage the HTTP server or register publications manually to it anymore.

Instead, the EPUB, PDF and CBZ navigators expect an instance of `HTTPServer` upon creation. They will take care of registering and removing the publication automatically from the provided server.

You can implement your own HTTP server using a third-party library. But the easiest way to migrate is to use the one provided in the new Readium package `ReadiumAdapterGCDWebServer`.

```swift
import ReadiumNavigator
import ReadiumAdapterGCDWebServer

let navigator = try EPUBNavigatorViewController(
    publication: publication,
    httpServer: GCDHTTPServer.shared
)
```

### Upgrading to the new Preferences API

The 2.5.0 release introduces a brand new user preferences API for configuring the EPUB and PDF Navigators. This new API is easier and safer to use. To learn how to integrate it in your app, [please refer to the user guide](Guides/Navigator/Preferences.md).

If you integrated the EPUB navigator from a previous version, follow these steps to migrate:

1. Get familiar with [the concepts of this new API](Guides/Navigator/Preferences.md#overview).
2. Migrate the local HTTP server from your app, [as explained in the previous section](#migrating-the-http-server).
3. Adapt your user settings interface to the new API using preferences editors. The [Test App](https://github.com/readium/swift-toolkit/blob/2.5.0/TestApp/Sources/Reader/Common/Preferences/UserPreferences.swift) and the [user guide](Guides/Navigator/Preferences.md#build-a-user-settings-interface) contain examples using SwiftUI.
4. [Handle the persistence of the user preferences](Guides/Navigator/Preferences.md#save-and-restore-the-user-preferences). The settings are not stored in the User Defaults by the toolkit anymore. Instead, you are responsible for persisting and restoring the user preferences as you see fit (e.g. as a JSON file).
    * If you want to migrate the legacy EPUB settings, you can use the helper `EPUBPreferences.fromLegacyPreferences()` which will create a new `EPUBPreferences` object after translating the existing user settings.
5. Make sure you [restore the stored user preferences](Guides/Navigator/Preferences.md#setting-the-initial-navigator-preferences-and-app-defaults) when initializing the EPUB navigator.

Please refer to the following table for the correspondence between legacy settings (from `UserSettings`) and new ones (`EPUBPreferences`).

| **Legacy**          | **New**                                                         |
|---------------------|-----------------------------------------------------------------|
| `appearance`        | `theme` (replaced by the color preferences in 4.0)              |
| `backgroundColor`   | `backgroundColor`                                               |
| `columnCount`       | `columnCount` (reflowable) and `spread` (fixed-layout)          |
| `fontFamily`        | `fontFamily`                                                    |
| `fontOverride`      | N/A (handled automatically)                                     |
| `fontSize`          | `fontSize`                                                      |
| `hyphens`           | `hyphens`                                                       |
| `letterSpacing`     | `letterSpacing`                                                 |
| `lineHeight`        | `lineHeight`                                                    |
| `pageMargins`       | `pageMargins`                                                   |
| `paragraphMargins`  | `paragraphSpacing`                                              |
| `publisherDefaults` | `publisherStyles` (removed in 4.0)                              |
| `textAlignment`     | `textAlign`                                                     |
| `textColor`         | `textColor`                                                     |
| `verticalScroll`    | `scroll`                                                        |
| `wordSpacing`       | `wordSpacing`                                                   |
| N/A                 | `fontWeight`                                                    |
| N/A                 | `imageFilter` (replaced by the image filter preferences in 4.0) |
| N/A                 | `language`                                                      |
| N/A                 | `ligatures`                                                     |
| N/A                 | `paragraphIndent`                                               |
| N/A                 | `readingProgression`                                            |
| N/A                 | `textNormalization`                                             |
| N/A                 | `typeScale` (removed in 4.0)                                    |
| N/A                 | `verticalText`                                                  |

### Edge tap and keyboard navigation

2.5.0 ships with a new `DirectionalNavigationAdapter` helper to turn pages with the arrows and space keyboard keys or taps on the edge of the screen. To use it, you need to implement the following `VisualNavigatorDelegate` methods.

```swift
extension ReaderViewController: VisualNavigatorDelegate {

    func navigator(_ navigator: VisualNavigator, didTapAt point: CGPoint) {
        let moved = DirectionalNavigationAdapter(navigator: navigator).didTap(at: point)
        if !moved {
            toggleNavigationBar()
        }
    }
    
    func navigator(_ navigator: VisualNavigator, didPressKey event: KeyEvent) {
        DirectionalNavigationAdapter(navigator: navigator).didPressKey(event: event)
    }
}
```

`DirectionalNavigationAdapter` offers a lot of customization options, take a look at the type documentation.


## 2.2.0

With this new release, we migrated all the [`r2-*-swift`](https://github.com/readium/?q=r2-swift) repositories to [a single `swift-toolkit` repository](https://github.com/readium/r2-testapp-swift/issues/404).

The same Readium libraries are available as before, but you will need to update the configuration of your dependency manager.

### Using Swift Package Manager

With SPM, instead of having one Swift Package per Readium library, we now have a single Readium Swift Package offering one product per Readium library.

First, remove all the Readium Swift Packages from your project setting, from the tab **Package Dependencies**. Then, add the new Swift Package using the following URL `https://github.com/readium/swift-toolkit.git`.

Xcode will then ask you which Package Product you want to add to your app. Add the ones you were using previously.

That's all, your project should build successfully.

### Using Carthage

Just replace the former Readium `Cartfile` statements with the new one:

```diff
+github "readium/swift-toolkit" ~> 2.2.0
-github "readium/r2-shared-swift" ~> 2.2.0
-github "readium/r2-streamer-swift" ~> 2.2.0
-github "readium/r2-navigator-swift" ~> 2.2.0
-github "readium/r2-opds-swift" ~> 2.2.0
-github "readium/r2-lcp-swift" ~> 2.2.0
```

Then, rebuild the libraries using `carthage update --platform ios --use-xcframeworks --cache-builds`. Carthage will build all the Readium libraries and their dependencies, but you are free to add only the ones you are using as before.

### Using CocoaPods

If you are using CocoaPods, you will need to update the URL to the Podspecs in your `Podfile`:

```diff
+  pod 'ReadiumShared', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.2.0/Support/CocoaPods/ReadiumShared.podspec'
+  pod 'ReadiumStreamer', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.2.0/Support/CocoaPods/ReadiumStreamer.podspec'
+  pod 'ReadiumNavigator', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.2.0/Support/CocoaPods/ReadiumNavigator.podspec'
+  pod 'ReadiumOPDS', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.2.0/Support/CocoaPods/ReadiumOPDS.podspec'
+  pod 'ReadiumLCP', podspec: 'https://raw.githubusercontent.com/readium/swift-toolkit/2.2.0/Support/CocoaPods/ReadiumLCP.podspec'

-  pod 'ReadiumShared', podspec: 'https://raw.githubusercontent.com/readium/r2-shared-swift/2.2.0/ReadiumShared.podspec'
-  pod 'ReadiumStreamer', podspec: 'https://raw.githubusercontent.com/readium/r2-streamer-swift/2.2.0/ReadiumStreamer.podspec'
-  pod 'ReadiumNavigator', podspec: 'https://raw.githubusercontent.com/readium/r2-navigator-swift/2.2.0/ReadiumNavigator.podspec'
-  pod 'ReadiumOPDS', podspec: 'https://raw.githubusercontent.com/readium/r2-opds-swift/2.2.0/ReadiumOPDS.podspec'
-  pod 'ReadiumLCP', podspec: 'https://raw.githubusercontent.com/readium/r2-lcp-swift/2.2.0/ReadiumLCP.podspec'
```

Then, run `pod install` to update your project.

### Using a fork

If you are integrating your own forks of the Readium modules, you will need to migrate them to a single fork and port your changes. Follow strictly the given steps and it should go painlessly.

1. Upgrade your forks to the latest Readium 2.2.0 version from the legacy repositories, as you would with any update. The 2.2.0 version is available on both the legacy repositories and the new `swift-toolkit` one. It will be used to port your changes over to the single repository.
2. [Fork the new `swift-toolkit` repository](https://github.com/readium/swift-toolkit/fork) on your own GitHub space.
3. In a new local directory, clone your legacy forks as well as the new single fork:
    ```sh
    mkdir readium-migration
    cd readium-migration
   
    # Clone the legacy forks
    git clone https://github.com/USERNAME/r2-shared-swift.git
    git clone https://github.com/USERNAME/r2-streamer-swift.git
    git clone https://github.com/USERNAME/r2-navigator-swift.git
    git clone https://github.com/USERNAME/r2-opds-swift.git
    git clone https://github.com/USERNAME/r2-lcp-swift.git
   
    # Clone the new single fork
    git clone https://github.com/USERNAME/swift-toolkit.git
    ```
4. Reset the new fork to be in the same state as the 2.2.0 release.
    ```sh
    cd swift-toolkit
    git reset --hard 2.2.0
    ```
5. For each Readium module, port your changes over to the new fork.
    ```sh
    rm -rf Sources/*/*
   
    # Copy module sources
    cp -r ../r2-shared-swift/r2-shared-swift/* Sources/Shared
    cp -r ../r2-streamer-swift/r2-streamer-swift/* Sources/Streamer
    cp -r ../r2-navigator-swift/r2-navigator-swift/* Sources/Navigator
    cp -r ../r2-opds-swift/readium-opds/* Sources/OPDS
    cp -r ../r2-lcp-swift/readium-lcp-swift/* Sources/LCP

    # Remove obsolete files
    rm -rf Sources/*/Info.plist
    rm -rf Sources/*/*.h
    ```
6. Review your changes, then commit.
    ```sh
    git add Sources
    git commit -m "Apply local changes to Readium"
    ```
7. Finally, pull the changes to upgrade to the latest version of the fork. You might need to fix some conflicts.
    ```sh
    git pull --rebase
    git push
    ```
   
Your fork is now ready! To integrate it in your app as a local Git clone or submodule, follow the instructions from the [README](../README.md).


## [2.0.0](https://github.com/readium/r2-testapp-swift/compare/2.2.0-beta.2...2.2.0)

Nothing to change in your app to upgrade from 2.0.0-beta.2 to the final 2.0.0 release! Please follow the relevant sections if you are upgrading from an older version.

R2 modules are referencing regular `.framework` files again instead of XCFrameworks, [to fix an issue with Xcode 12.5](https://github.com/readium/r2-testapp-swift/issues/351#issuecomment-829250100). No change should be needed in your app though.

Note that all the APIs marked as deprecated in previous versions are now unavailable. You will need to follow the warning instructions if you were still using them.


## [2.0.0-beta.2](https://github.com/readium/r2-testapp-swift/compare/2.2.0-beta.1...2.2.0-beta.2)

This is the last beta before the final 2.0.0 release.

### Using XCFrameworks to build with Xcode 12

This new version requires Xcode 12 and Carthage 0.37.0 to work and is now using XCFrameworks for its dependencies. You will need to upgrade your app to use XCFrameworks as well.

Migrating a project to XCFrameworks is [explained on Carthage's repository](https://github.com/Carthage/Carthage#migrating-a-project-from-framework-bundles-to-xcframeworks) and you can see [an example of how it was done in `r2-testapp-swift`](https://github.com/readium/r2-testapp-swift/commit/1a3fc2bb25f0d1cf17a60e7cdb8756a0dbb6a3f6). Here is a breakdown of the steps to follow:

1. Delete your `Carthage/Build` folders to remove any existing framework bundles.
2. Upgrade your `Cartfile` to the latest dependency versions (see `r2-testapp-swift`).
3. Clear Carthage and Xcode's cache
    ```shell
    $ rm -rf ~/Library/Developer/Xcode/DerivedData
    $ rm -rf ~/Library/Caches/org.carthage.CarthageKit
    $ rm -rf ~/Library/Caches/carthage
    ```
4. Run `carthage update --use-xcframeworks --platform ios --cache-builds` to build the XCFrameworks.
5. Remove references to the old frameworks in each of your targets:
    * **WARNING**: `R2LCPClient.framework` is not XCFramework-ready, so you need to keep it as-is.
    * Delete references to Carthage frameworks from the target's **Frameworks, Libraries, and Embedded Content** section and/or its **Link Binary with Libraries** build phase.
    * Delete references to Carthage frameworks from any **Copy Files** build phases.
    * Remove all Carthage frameworks except `R2LCPClient.framework` from the target's `carthage copy-frameworks` build phase, if present.
6. Add references to XCFrameworks in each of your targets:
    * In the **General** settings tab, in the **Frameworks, Libraries, and Embedded Content** section, drag and drop each XCFramework from the `Carthage/Build` folder on disk.

#### Troubleshooting

If after migrating to XCFrameworks you experience some build issues like **Could not find module 'ReadiumShared' for target 'X'**, try building the `r2-shared-swift` target with Xcode manually, before building your app. If you know of a better way to handle this, [please share it with the community](https://github.com/readium/r2-testapp-swift/issues/new).

### LCP

#### Providing `liblcp`/`R2LCPClient` to `r2-lcp-swift`

[The dependency to `R2LCPClient.framework` was removed from `r2-lcp-swift`](https://github.com/readium/r2-lcp-swift/pull/112), which means:
  * Now `r2-lcp-swift` works as a regular Carthage dependency, you do not need to use a submodule anymore.
  * You do not need to modify `r2-lcp-swift`'s `Cartfile` anymore to add the private `liblcp` dependency.

However, you must provide a `R2LCPClient` facade to `LCPService` in your app. [See `r2-lcp-swift`'s README for up-to-date explanation](https://github.com/readium/r2-lcp-swift) or use the following snippet.

```swift
import R2LCPClient
import ReadiumLCP

let lcpService = LCPService(client: LCPClient())

/// Facade to the private R2LCPClient.framework.
class LCPClient: ReadiumLCP.LCPClient {

    func createContext(jsonLicense: String, hashedPassphrase: String, pemCrl: String) throws -> LCPClientContext {
        return try R2LCPClient.createContext(jsonLicense: jsonLicense, hashedPassphrase: hashedPassphrase, pemCrl: pemCrl)
    }

    func decrypt(data: Data, using context: LCPClientContext) -> Data? {
        return R2LCPClient.decrypt(data: data, using: context as! DRMContext)
    }

    func findOneValidPassphrase(jsonLicense: String, hashedPassphrases: [String]) -> String? {
        return R2LCPClient.findOneValidPassphrase(jsonLicense: jsonLicense, hashedPassphrases: hashedPassphrases)
    }

}
```

##### Troubleshooting

If you experience the following crash during runtime:

> dyld: Library not loaded: @rpath/R2LCPClient.framework/R2LCPClient

Make sure you embed the `R2LCPClient.framework` with a **Copy Carthage Frameworks** build phase. [See Carthage's README](https://github.com/Carthage/Carthage).

#### New loan renew API

[The Renew Loan LCP API got revamped](https://github.com/readium/r2-lcp-swift/pull/107) to better support Web vs PUT interactions. You need to provide an implementation of `LCPRenewDelegate` to `LCPLicense::renewLoan()`. Readium ships with a default `LCPDefaultRenewDelegate` implementation using `SFSafariViewController` for web interactions.

[See this commit for a migration example in `r2-testapp-swift`](https://github.com/readium/r2-testapp-swift/commit/79a00703c854a52b2272c042fd44e3bbabfeee8a).

## [2.0.0-beta.1](https://github.com/readium/r2-testapp-swift/compare/2.2.0-alpha.2...2.2.0-beta.1)

The version 2.0.0-beta.1 is mostly stabilizing the new APIs and fixing existing bugs. There's only two changes which might impact your codebase.

### Replacing `Format` by `MediaType`

To simplify the new format API, [we merged `Format` into `MediaType`](https://github.com/readium/architecture/pull/145) to offer a single interface. If you were using `Format`, you should be able to replace it by `MediaType` seamlessly.

### Replacing `File` by `FileAsset`

[`Streamer.open()` is now expecting an implementation of `PublicationAsset`](https://github.com/readium/architecture/pull/147) instead of an instance of `File`. This allows to open publications which are not represented as files on the device. For example a stream, an URL or any other custom structure.

Readium ships with a default implementation named `FileAsset` replacing the previous `File` type. The API is the same so you can just replace `File` by `FileAsset` in your project.


## [2.0.0-alpha.2](https://github.com/readium/r2-testapp-swift/compare/2.2.0-alpha.1...2.2.0-alpha.2)

The 2.0.0 introduces numerous new APIs in the Shared Models, Streamer and LCP libraries, which are detailed in the following proposals. We highly recommend skimming over the "Developer Guide" section of each proposal before upgrading to this new major version.

* [Format API](https://readium.org/architecture/proposals/001-format-api)
* [Composite Fetcher API](https://readium.org/architecture/proposals/002-composite-fetcher-api)
* [Publication Encapsulation](https://readium.org/architecture/proposals/003-publication-encapsulation)
* [Publication Helpers and Services](https://readium.org/architecture/proposals/004-publication-helpers-services)
* [Streamer API](https://readium.org/architecture/proposals/005-streamer-api)
* [Content Protection](https://readium.org/architecture/proposals/006-content-protection)

[This `r2-testapp-swift` commit](https://github.com/readium/r2-testapp-swift/commit/f2f7ed059c4159dfde0549968aa3c564b8278a16) showcases all the changes required to upgrade the Test App.

[Please reach out on Slack](http://readium-slack.herokuapp.com/) if you have any issue migrating your app to Readium 2.0.0, after checking the [troubleshooting section](#troubleshooting).

### Replacing the Parsers with `Streamer`

Whether you were using individual `PublicationParser` implementations or `Publication.parse()` to open a publication, you will need to replace them by an instance of `Streamer` instead.

#### Opening a Publication

Call `Streamer::open()` to parse a publication. It will return asynchronously a self-contained `Publication` model which handles metadata, resource access and DRM decryption. This means that `Container`, `PubBox` and `DRM` are not needed anymore, you can remove any reference from your app.

The `allowUserInteraction` parameter should be set to `true` if you intend to render the parsed publication to the user. It will allow the Streamer to display interactive dialogs, for example to enter DRM credentials. You can set it to `false` if you're parsing a publication in a background process, for example during bulk import.

```swift
let streamer = Streamer()

streamer.open(file: File(url: url), allowUserInteraction: true) { result in
    switch result {
    case .success(let publication):
        // ...
    case .failure(let error):
        alert(error.localizedDescription)
    case .cancelled:
        break
    }
}
```

#### Error Feedback

In case of failure, a `Publication.OpeningError` is returned. It implements `LocalizedError` and can be used directly to present an error message to the user.

If you wish to customize the error messages or add translations, you can override the strings declared in `r2-shared-swift/Resources/Localizable.strings` in your own app bundle. This goes for LCP errors as well, which are declared in `readium-lcp-swift/Resources/Localizable.strings`.

#### Advanced Usage

`Streamer` offers other useful APIs to extend the capabilities of the Readium toolkit. Take a look at its documentation for more details, but here's an overview:

* Add new custom parsers.
* Integrated DRM support, such as LCP.
* Provide different implementations for third-party tools, e.g. ZIP, PDF and XML.
* Customize the `Publication`'s metadata or `Fetcher` upon creation.
* Collect authoring warnings from parsers.

### Extracting Publication Covers

Extracting the cover of a publication for caching purposes can be done with a single call to `publication.cover`, instead of reaching for a `Link` with `cover` relation. You can use `publication.coverFitting(maxSize:)` to select the best resolution without exceeding a given size. It can be useful to avoid saving very large cover images.

```diff
-let cover = publication.coverLink
-    .flatMap { try? container.data(relativePath: $0.href) }
-    .flatMap { UIImage(data: $0) }

+let cover = publication.coverFitting(maxSize: CGSize(width: 100, height: 100))
```

### LCP and Other DRMs

#### Opening an LCP Protected Publication

Support for LCP is now fully integrated with the `Streamer`, which means that you don't need to retrieve the LCP license and fill `container.drm` yourself after opening a `Publication` anymore.

To enable the support for LCP in the `Streamer`, you need to initialize it with a `ContentProtection` implementation provided by `r2-lcp-swift`.

```swift
let lcpService = LCPService()
let streamer = Streamer(
    contentProtections: [
        lcpService.contentProtection()
    ]
)
```

Then, to prompt the user for their passphrase, you need to set `allowUserInteraction` to `true` and provide the instance of the hosting `UIViewController` with the `sender` parameter when opening the publication.

```swift
streamer.open(file: File(url: url), allowUserInteraction: true, sender: hostViewController)
```

Alternatively, if you already have the passphrase, you can pass it directly to the `credentials` parameter. If it's valid, the user won't be prompted.

#### Customizing the Passphrase Dialog

The LCP Service now ships with a default passphrase dialog. You can remove the former implementation from your app if you copied it from the test app. But if you still want to use a custom implementation of `LCPAuthenticating`, for example to have a different layout, you can pass it when creating the `ContentProtection`.

```swift
lcpService.contentProtection(with: CustomLCPAuthentication())
```

#### Presenting a Protected Publication with a Navigator

In case the credentials were incorrect or missing, the `Streamer` will still return a `Publication`, but in a "restricted" state. This allows reading apps to import publications by accessing their metadata without having the passphrase.

But if you need to present the publication with a Navigator, you will need to first check if the `Publication` is not restricted.

Besides missing credentials, a publication can be restricted if the Content Protection returned an error, for example when the publication is expired. In which case, you must display the error to the user by checking the presence of a `publication.protectionError`.

```swift
if !publication.isRestricted {
    presentNavigator(publication)

} else if let error = publication.protectionError {
    // A status error occurred, for example the publication expired
    alert(error)

} else {
    // User cancelled the unlocking, for example by dismissing a passphrase dialog.
}
```

#### Accessing an LCP License Information

To check if a publication is protected with a known DRM, you can use `publication.isProtected`.

If you need to access an LCP license's information, you can use the helper `publication.lcpLicense`, which will return the `LCPLicense` if the publication is protected with LCP and the passphrase was known. Alternatively, you can use `LCPService::retrieveLicense()` as before.

#### Acquiring a Publication from an LCPL

`LCPService.importPublication()` was replaced with `acquirePublication()`, which returns a cancellable task. It doesn't require the user to enter its passphrase anymore to download the publication.

```swift
let acquisition = lcpService.acquirePublication(
    from: lcpl,
    onProgress: { progress in ... },
    completion: { result in ... }
)
acquisition.cancel()
```

#### Supporting Other DRMs

You can integrate additional DRMs, such as Adobe ACS, by implementing the `ContentProtection` protocol. This will provide first-class support for this DRM in the Streamer and Navigator.

Take a look at the [Content Protection](https://readium.org/architecture/proposals/006-content-protection) proposal for more details. [An example implementation can be found in `r2-lcp-swift`](https://github.com/readium/r2-lcp-swift/tree/develop/readium-lcp-swift/Content%20Protection).

### Troubleshooting

#### Tried to present the LCP dialog without providing a `UIViewController` as `sender`

To be able to present the LCP passphrase dialog, the default `LCPDialogAuthentication` needs a hosting view controller as context. You must provide it to the `sender` parameter of `Streamer::open()`, if `allowUserInteraction` is true.

```swift
streamer.open(file: File(url: url), allowUserInteraction: true, sender: hostViewController)
```

#### Assertion failed: The provided publication is restricted. Check that any DRM was properly unlocked using a Content Protection.

Navigators will refuse to be opened if a publication is protected and not unlocked. You must check if a publication is not restricted by following [these instructions](#presenting-a-protected-publication-with-a-navigator).

