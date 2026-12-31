<!-- Guide and changelog reviewed at commit 608de31fe. Updated by the `update-upgrade-skill` skill. -->

# Notes for upgrading to Readium 4

These notes complete the migration guide. They have two parts: [Not in the guide](#not-in-the-guide) and [By section of the guide](#by-section-of-the-guide). The labels, such as **Silent:**, are explained in "Read the notes" in the `SKILL.md` of `upgrade-readium`.

## Not in the guide

### General

- **Ask:** if the iOS deployment target is lower than the minimum, raise it? It is required. Tell which iOS versions are dropped.
- **3.9.0, Ask:** if the app uses Carthage, move to Swift Package Manager or CocoaPods? It is required, as Readium doesn't support Carthage anymore. Recommend Swift Package Manager.
- **3.9.0, Silent:** search for `DirectionalNavigationAdapter`. If the adapter is not stored in a property, the edge taps and arrow keys no longer turn the pages. Store it in the object that owns the navigator.
- **4.0.0-alpha.1:** remove `ReadiumAdapterGCDWebServer` and `ReadiumInternal` from the dependencies and the imports.
- If the target is 4.0.0-alpha.1 to 4.0.0-alpha.3, search for `ReadiumAdapterLCPSQLite` in the app and its git history. If any version of the app used it, don't upgrade to this target, because it has no migrator for the LCP data. Ask the user to choose a later version, or to wait for the next release if there is none.

### Removed deprecated APIs

Skip this note if the current version is already 4.x.

Readium 4 removes the APIs deprecated during the 3.x releases. An app on an older 3.x version may still use them without any warning:

| Removed API | Replacement |
|---|---|
| `CBZNavigatorViewController` | Open the CBZ publications with `EPUBNavigatorViewController`. |
| `DirectionalNavigationAdapter(navigator:)`, `didTap(at:)` and `didPressKey(event:)` | `bind(to:)`. See "New Input API" in the guide. |
| `StringSearchService` | `ContentSearchService` |
| `GCDHTTPServer` and the `httpServer` parameter of the navigators | None, the navigators don't need an HTTP server anymore. |
| `EPUBNavigatorViewController.Viewport` | `NavigatorViewport` |
| `readingOrder` and `progressions` of a viewport | `resources` |
| `close()`, `use(_:)` and `borrowed()` of a `Resource` | None, the resources are closed when they are deallocated. |

- If another removed API is not in the guide, search for its deprecation message in the source of the last 3.x release (`@available(*, deprecated`).
- After moving the CBZ publications to the EPUB navigator, check that their settings screen, saved preferences and input observers still work. If the app hides its settings for the CBZ publications, keep them hidden.

### From the changelog

- **3.5.0, Silent:** `EPUBNavigatorViewController.Configuration.contentInset` includes the safe area since this version. Before, it was added to the values of the app. Add it to them when moving them to a `ContentInsetPolicy`, otherwise the margins get smaller.
- **3.7.0, Silent:** the CBZ and audiobook archives no longer get a title from the name of their folder. When importing one, check that the app uses the file name if `publication.metadata.title` is `nil`.
- **3.8.0, Silent:** when a fixed-layout EPUB is displayed with two pages side by side, its first page is now alone, unless the publication gives its position. List this in the visible changes.
- **3.9.0, Silent:** the `totalProgression` reported by the EPUB navigator is no longer rounded to the closest position. Search for the code comparing it with a saved value, for example to tell if the current page is bookmarked.
- **3.9.0, Silent:** search and text-to-speech now support PDF. An app showing their buttons from `isSearchable` or `canSpeak(publication:)` will show them for the PDFs too. Offer the search as a new feature. Recommend hiding text-to-speech for the PDFs, because the changelog says that it isn't ready: the text is not split well into sentences. Hide the buttons that the user doesn't want.
- **4.0.0-alpha.1, Silent:** reading a resource in a cancelled task now fails with `ReadError.cancelled`. Don't show it to the user as an error.
- **4.0.0-alpha.2, Silent:** when a fixed-layout EPUB is displayed with two pages side by side, a page displayed alone is now centered, unless the publication gives its position. List this in the visible changes.

## By section of the guide

### Preferences are no longer `Codable`

- **Search:** `EPUBPreferences`, `PDFPreferences` and `AudioPreferences` near `JSONEncoder`, `JSONDecoder`, `Codable`, `UserDefaults` or a database column. Search also for `Codable` types of the app holding a Readium value, such as `Color`, `FontFamily`, `Theme`, `Fit` or `Spread`.
- **Ask:** migrate the saved preferences, or reset them? Recommend migrating them.
- **Ask:** where to store the new settings, only if there is no obvious place. Recommend the current storage.
- If the app already has its own settings model, reuse it. Otherwise, create one holding only the settings offered by the app. Save the Readium types as raw values, not as Readium types.
- **Prepare:** if the app saves the preferences of Readium, introduce the settings model on the current version. Read the old data with the types of Readium 3, and replace them with the `Legacy*Preferences` types during the upgrade, as users can skip an update of the app. The changes of [Saved preferences](#saved-preferences) then also apply to the values already saved in the new model.
- Save the new model under a **new key or column**. With the old key, the old JSON could be partially decoded as the new model, without any error.
- Don't use the `Legacy*Preferences` types as the settings model. They can only be decoded, and will be removed.
- If the app saves some preferences for each publication and shares the others, keep the same split.

### Saved preferences

- **Silent:** halve the saved `letterSpacing`. Readium 3 divided it by two, and Readium 4 doesn't. On iPhone, the spacing is still narrower than before when the font size is above 100%, and wider below. Don't compensate for it, as the right value would depend on the device.
- **Ask:** if the app saved preferences without `publisherStyles` and didn't set its default value to `false`, some of them had no effect and will now apply. Drop them, or apply them? Recommend dropping them, to keep the same rendering. The section of the guide lists them.
- Check the saved font families against the decision taken for [Bundled fonts](#bundled-fonts).

### The preferences editors are removed

- Keep the same controls on the settings screen, and connect them to the settings model of the app.
- The editors provided the ranges, steps and formats. If the app relied on them, copy the values from the source of the current version, in `Sources/Navigator/EPUB/Preferences/EPUBPreferencesEditor.swift` and its PDF and audio equivalents.
- Halve the range and the step of `letterSpacing`: `0...1` with a step of `0.1` becomes `0...0.5` with a step of `0.05`. If it's displayed as a percentage, tell the user that the values change.
- **Ask:** remove the controls with no effect anymore, such as the publisher styles toggle or the type scale? Recommend removing them.

### Upgrade to Readium CSS v2

- On iPhone with iOS 27.3, bold and italic text can be larger than the text around it. This is a bug in Readium CSS, which will be fixed in the toolkit. Don't work around it in the app, and don't mention it in the report.

### Readium CSS properties

- **Silent:** search for `--RS__`, `--USER__` and `readium-` in the CSS, HTML and JavaScript of the app, including the strings in Swift files such as the `HTMLDecorationTemplate`. Many Readium CSS variables changed, and an unknown one is ignored without any error.

### Line length and page margins

- Use the new default values. Don't offer to restore the old layout, but list this in the visible changes of the report.
- The saved EPUB positions and bookmarks don't need a migration. They are stored as a percentage of the chapter, so with the new layout they can open about one page away. This is expected: don't try to fix it, and don't list it in the report.

### Themes

- Keep the themes offered by the app, with the colors listed in the guide.
- If the app uses the colors of `Theme` for its own interface, define them in the app.

### Bundled fonts

- **Search:** `openDyslexic`, `accessibleDfA`, `iaWriterDuospace`, and the names `OpenDyslexic`, `AccessibleDfA` and `IA Writer Duospace`.
- **Silent:** a font given by its name still compiles, but the text is displayed with another font.
- **Ask:** if the app offers one of these fonts, add its files to the app, or remove it? Recommend adding the files.
- The font files and some of their licenses are in the source of the current version, under `Sources/Navigator/EPUB/Assets/Static`. Copy the license along with the font.
- If a font is removed, replace it with the default font in the saved settings.

### Content insets

- Before moving a delegate method to a policy, check that the current version really calls it. Swift ignores it, without any warning, if it's implemented in a subclass while the superclass already conforms to `VisualNavigatorDelegate`. In this case, delete it and use the default policy, otherwise the insets change.
- **Ask:** if the app displays PDFs or fixed-layout EPUBs on iPhone, use the new insets of the fixed layouts, or keep the current ones with the code of the guide? Recommend the new ones: the pages don't move anymore when the status bar is toggled.
- **Silent:** a policy must not depend on a state of the app, such as visible toolbars, because the navigator doesn't call it again when this state changes. If an inset depends on one, use a fixed inset leaving enough room, and list it in the visible changes.

### Migrating the LCP data from Readium 3.x

- **Search:** `ReadiumAdapterLCPSQLite`, `LCPSQLiteLicenseRepository` and `LCPSQLitePassphraseRepository`. Search the git history too: the app may have moved to the Keychain without migrating the data.
- Always add the migrator if any version of the app used the SQLite repositories, even an old one or a beta. Don't ask whether to add it, and don't assume that nobody has the old database anymore: without the migrator, these users must type their passphrases again and lose the remaining rights of their licenses. It doesn't overwrite newer data. Tell the user that you add it, and why.
- If the app already migrates the data with `migrate(to:)` from 3.8, replace this code with the migrator.
- If the app already uses the Keychain or its own repositories, keep them and skip the next two questions.
- **Ask:** move the data to the Keychain, or to repositories of the app? Recommend the Keychain.
- **Ask:** sync the passphrases with iCloud Keychain? SQLite kept them on the device. Recommend syncing them, which is the default, so that users don't type them again on their other devices. To opt out, use `LCPKeychainPassphraseRepository(synchronizable: false)`.
- **Silent:** the migrator must finish before any publication is opened, otherwise the rights of its license are lost. Check every way to open one: library, last book restored at launch, file opened from another app, deep link, download, extension.
- Give the same repositories to the migrator and to the `LCPService`.

### Resource loading errors

- **Silent:** search for `didFailToLoadResourceAt`. With a `RelativeURL`, the method still compiles but is never called.

### End of the publication

- **Silent:** search for `shouldPlayNextResource`, and for comparisons with `MediaPlaybackState` such as `!= .paused` or `== .playing`.

### Handling audio interruptions in a custom `AudioSessionUser`

- **Silent:** the `play()` method of an `AudioSessionUser` still compiles, but is not called anymore after an interruption. Keep it only if the app calls it.

### Audio metadata

- If the app stores the metadata of its audiobooks, don't refresh the ones already in the library. Tell the user that new imports may have a different title or authors.

### Text-to-speech voices

- **Search:** where the app saves the voice identifier.
- Convert the saved identifier as shown in the guide. If the voice is no longer installed, keep the identifier and use the default voice.
- Save a voice per language from now on, otherwise a new choice is lost at the next launch.

### EPUB bitmap fallbacks are no longer swapped in the reading order

- Some EPUBs, mostly comics, provide each page as an XHTML document and as an image. From 3.7.0, Readium 3 only kept the image, so the saved positions point to it. Readium 4 displays the XHTML document by default, and reports positions pointing to it. Skip this note if the current version is older than 3.7.0.
- **Search:** where the app compares positions, for example to tell if the current page is bookmarked, to list the highlights of a chapter, or to compute a progression.
- **Ask:** only if the app compares saved positions with the current one. The question is about these comparisons: with the XHTML documents, an old bookmark still opens the right page, but this page no longer looks bookmarked. Keep the images, or display the XHTML documents and convert the saved positions? Recommend the images, with `preferredResourceVariant: .image`.
- If the app doesn't compare them, use `.image` without asking, to keep the same pages.
- **Silent:** with `.image`, the positions reported by the navigator are not in `publication.readingOrder` anymore. Search for the code looking for a `locator.href` in it, for example with `firstIndexWithHREF`, and use `navigator.readingOrder` instead. The table of contents, the search results and `publication.positions()` also point to the XHTML documents.

### Swift 6 and strict concurrency

- Don't turn on the Swift 6 language mode in the app. It isn't needed.
- Don't silence an error with `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` without checking that it's safe. Explain each use in the report.

### Updated `stream(...)` signature for custom `HTTPClient`

- **Silent:** search for `isSuccess` on an `HTTPStatus`. It is now `false` for the `3xx` codes.

### Internal helpers are no longer public

- When a small extension is missing, copy its implementation from the source of the current version, in `Sources/Internal` or `Sources/Shared`. Keep only what the app uses.

### Removal of the `sender` parameter from the LCP authentication APIs

- **Silent:** `LCPDialogAuthentication` holds its delegate weakly. Without another strong reference, the passphrase dialog never appears. Store the delegate next to the `LCPService`.
- Present the dialog from the top view controller at that time. A view controller captured at launch may not be visible anymore.

### Storing the `DirectionalNavigationAdapter`

- **Search:** `DirectionalNavigationAdapter`.
- **Silent:** if the adapter is not stored in a property, the edge taps and arrow keys no longer turn the pages. Store it in the object that owns the navigator.

### Deprecated Viewport Method in `EPUBNavigatorDelegate`

- **Silent:** search for `viewportDidChange`. With an `EPUBNavigatorViewController` parameter, the method still compiles but is never called.

### Migrating to `JSONValue` for JSON Parsing

- **Silent:** search for `otherMetadata`, `properties` and other JSON dictionaries followed by `as?`. The cast compiles with a warning, but always returns `nil`.
- If the app saves locators as JSON, check that the new code writes the same format and reads the existing data.

### Migrating LCP Repositories from SQLite to the Keychain

- Skip this section when upgrading to 4.x, and use "Migrating the LCP data from Readium 3.x" instead.

### LCP Dialog Localization Keys

- **Silent:** search all the `.strings` and `.xcstrings` files for `ReadiumLCP.`. With the old keys, the dialog falls back on the default texts.
