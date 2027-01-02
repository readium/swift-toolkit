# Changelog

All notable changes to this project will be documented in this file. Take a look at [the migration guide](docs/Migration%20Guide.md) to upgrade between two major versions.


## [Unreleased]

### Added

* New `upgrade-readium` skill to upgrade Readium in your app with a coding agent, [see the migration guide](docs/Migration%20Guide.md#upgrading-with-an-ai-agent).

#### Navigator

* New EPUB preferences for reflowable resources:
    * `optimalLineLength`, `minimalLineLength` and `maximalLineLength` set the number of characters per line, measured in the selected font. The navigator uses them to choose the number of columns and limit the width of the lines, [see the user guide](docs/Guides/Navigator/Preferences.md#line-length-and-margins).
    * `linkColor` and `visitedColor` change the color of the hyperlinks.
    * `blendImages`, `darkenImages`, `invertGaiji` and `invertImages` filter the images, [see the user guide](docs/Guides/Navigator/Preferences.md#image-filters).
    * `fontWidth` changes the width of the glyphs, with the fonts supporting it.
    * `noRuby` hides the ruby (furigana) annotations in CJK publications.
* New `settings(for:)` API on the navigators (`Configurable`) to get the settings they would apply with given preferences, without submitting them. Check which settings apply to the current publication with `isApplicable(_:)`, e.g. to disable the controls of a settings screen, [see the user guide](docs/Guides/Navigator/Preferences.md#build-a-user-settings-interface).
* Japanese publications following the EBPAJ EPUB 3 production guide are now rendered with the iOS fonts, such as Hiragino Mincho and Hiragino Sans, instead of the Windows fonts they reference.
* New `ContentInsetPolicy` to compute the insets around the publication content, given in the navigator configuration. Extend the `clearingSystemBars(minimum:)` and `clearingCutoutEdges` presets with `map(_:)`, or write your own, [see the user guide](docs/Guides/Navigator/Navigator.md#content-insets).

#### LCP

* The optional `ReadiumAdapterLCPSQLite` module is back with only a `LCPSQLiteMigrator`, which moves the passphrases, device registrations and remaining rights saved by Readium 3.x from SQLite to the Keychain repositories, or to your own. It no longer depends on `SQLite.swift`, [see the migration guide](docs/Migration%20Guide.md#migrating-the-lcp-data-from-readium-3x).

### Changed

#### Shared

* `Language` is now parsed from its BCP 47 tag, [see the migration guide](docs/Migration%20Guide.md#language).

#### Navigator

* Upgraded Readium CSS to version 2.0.5 in the EPUB navigator, which changes several EPUB preferences, [see the migration guide](docs/Migration%20Guide.md#upgrade-to-readium-css-v2).
    * Removed the `theme` preference. Build your themes from the `textColor`, `backgroundColor`, `linkColor` and `visitedColor` preferences instead.
    * Replaced the `imageFilter` preference with `blendImages`, `darkenImages`, `invertGaiji` and `invertImages`, which are applied with any colors.
    * Removed the `publisherStyles` preference. The preferences take effect as soon as they are set.
    * Removed the `typeScale` preference.
    * `columnCount` is now an `Int?`, where `nil` means an automatic number of columns.
    * `pageMargins` is now a factor applied to the minimal margins on each side of the lines.
    * `letterSpacing` is no longer halved: `1.0` is now `1rem` instead of `0.5rem`, like in the other Readium toolkits.
* The EPUB navigator now adapts the number of columns and the length of the lines to the screen size and the font:
    * The lines are limited to a maximal length by default. Set `maximalLineLength` to `.infinity` to let them take all the available width.
    * When you request several columns with `columnCount`, fewer columns are displayed if the lines would be shorter than `minimalLineLength`, whose default value depends on the device. Set `minimalLineLength` to `0` to always display the requested number of columns.
    * In automatic mode (`columnCount = nil`), as many columns as the screen can hold are displayed, instead of at most two.
    * The line lengths follow the font, its size, weight, width and letter spacing, so a larger font displays fewer columns with about the same number of characters per line.
* Removed the OpenDyslexic, AccessibleDfA and iA Writer Duospace fonts bundled with the toolkit, [see the migration guide](docs/Migration%20Guide.md#bundled-fonts).
* SVG documents in the reading order of an EPUB are now rendered as fixed-layout pages, even in a reflowable publication.
* On iPhone, the fixed layouts (EPUB FXL, PDF, etc.) only clear the cutouts along a whole edge, such as the notch or the Dynamic Island. From iOS 27.1, this replaces the whole safe area of the window, so the pages don't move when the status bar is toggled, [see the migration guide](docs/Migration%20Guide.md#content-insets).

### Removed

#### Navigator

* The `Preferences` types and their values are no longer `Codable`. Persist your own settings model and derive the preferences from it instead, [see the migration guide](docs/Migration%20Guide.md#preferences-are-no-longer-codable).
* The preferences editors (e.g. `EPUBPreferencesEditor`) are removed. Edit the preferences in your own settings model, and check which settings apply with `navigator.settings(for:)` and `isApplicable(_:)`, [see the migration guide](docs/Migration%20Guide.md#the-preferences-editors-are-removed).
* `VisualNavigatorDelegate.navigatorContentInset(_:)`, `EPUBNavigatorDelegate.navigator(_:contentInsetFor:)` and `EPUBNavigatorViewController.Configuration.contentInset` are removed. Use a `ContentInsetPolicy` in the navigator configuration instead, [see the migration guide](docs/Migration%20Guide.md#content-insets).

#### LCP

* The default implementation of `LCPClient.getSupportedLCPProfileURIs()` is removed. Implement it in your `LCPClient` facade, [see the migration guide](docs/Migration%20Guide.md#supported-lcp-profiles-in-lcpclient).

### Fixed

#### Shared

* `DocumentTypes.supportedUTTypes` now includes the types the system registered for the supported file extensions. Files such as `.cbz` were disabled in the document pickers when another app exported its own type for their extension.
* Fixed a crash when reading a very large range from a `BufferingResource`, such as `1000 ..< .max`.
* Fixed the missing cover of EPUBs declaring their cover image as the fallback of an HTML cover page listed in the landmarks.

#### Navigator

* The `AudioNavigator` now resumes by itself after the network stalls, instead of stopping until the app returns to the foreground when it is in the background.
* The lock screen controls of the `AudioNavigator` no longer disappear when the playback moves on to the next resource in the background (contributed by [@ddfreiling](https://github.com/readium/swift-toolkit/pull/945)).
* The `AudioNavigator` now pauses when a resource fails to load, instead of staying in the `.loading` state.
* Fixed EPUB preferences submitted with `submitPreferences(_:)` while a resource loads, which were sometimes overridden by older ones.
* `EPUBNavigatorViewController.evaluateJavaScript(_:)` now always waits for the resource to be set up, and fails with `EPUBError.spreadNotLoaded` instead of waiting forever when the resource is removed before it loads.
* The `EPUBNavigatorViewController` now reports the location of a fixed-layout publication as soon as the current spread is loaded, instead of after the preloaded spreads around it (contributed by [@arimendelow](https://github.com/readium/swift-toolkit/pull/934)).
* [#946](https://github.com/readium/swift-toolkit/issues/946) Fixed paginated reflowable EPUB resources sometimes opening on their first page instead of the requested location, when the web view was slow to render (contributed by [@Jackolix](https://github.com/readium/swift-toolkit/pull/947)).


## [4.0.0-alpha.3] - 2026-11-16

### Added

#### Shared

* New experimental `Publication.timeline()` API to locate the current chapter, measure what is left in it and step through the chapters, [see the user guide](docs/Guides/Timeline.md).
    * A `Timeline` lays out the table of contents on the reading order, measured in time, pages or positions depending on the publication.
    * `Timeline.segments(maxDepth:)` splits the reading order into consecutive segments covering it from start to end, each with its current table of contents entry, if any.

#### Navigator

* New playback controls and states for the `AudioNavigator`:
    * `stop()` stops the playback and ends the audio session.
    * `MediaPlaybackState.ended` is reported when the playback reaches the end of the publication, by playing or seeking up to it.
    * `MediaPlaybackState.playsWhenReady` indicates whether the player is playing or will as soon as it is ready, e.g. to choose between a play and a pause button.
* New text-to-speech settings in `PublicationSpeechSynthesizer`:
    * `Configuration.speed` and `Configuration.pitch` adjust the speech rate and pitch, [see the user guide](docs/Guides/TTS.md#speed).
    * `Configuration.voices` selects a voice per language, so that each utterance of a multilingual publication is spoken with the voice of its language, [see the user guide](docs/Guides/TTS.md#voice).
    * `Configuration.prefersAssistiveTechnologyVoice` speaks with the voice selected in the accessibility settings of the device.
    * `voice(for:)` returns the voice speaking a language, e.g. to show it in a voice picker.

#### Streamer

* Audio publications without a manifest, such as a standalone M4B or MP3 file or a container of audio files, now have a table of contents built from the chapters embedded in their audio files.
    * The audio files of a ZIP or ZAB package are read too, when the package is stored on the device and its files are stored without compression, [see the user guide](docs/Guides/Navigator/Audiobook.md#metadata-of-audio-files).
    * `AudioParser.Configuration.containerEntriesMetadataPolicy` reads the audio files of a remote package, or opens a package without reading them.
    * New `AudioMetadataReader` to customize how `AudioParser` reads the metadata of each audio file.
* Audiobooks without a table of contents now get one from the titles of their reading order resources. Disable it with `AudioParser.Configuration.generatesTableOfContentsFromReadingOrder` and `ReadiumWebPubParser.Configuration.generatesAudiobookTableOfContentsFromReadingOrder`.

### Changed

#### Shared

* `Locator.Locations.fragments` is now an array of `URLFragment`, percent-encoded in memory and in the JSON. Locators serialized by previous versions are still readable, [see the migration guide](docs/Migration%20Guide.md#percent-encoded-locator-fragments).
* The audio session APIs changed, [see the migration guide](docs/Migration%20Guide.md#audio-session-changes):
    * `AudioSessionManaging.start(with:isPlaying:)` is now `async`, so that the audio session is activated off the main thread. It returns when the audio session is ready to play.
    * `AudioSessionManaging.end(with:)` takes the `AudioSessionUser` instead of an `AudioSessionToken`, which is removed.
    * `AudioSessionUser.play()` is removed. Conformers must implement the new interruption hooks instead.
* `NowPlayingInfo.Media.chapterNumber` moved to `NowPlayingInfo.Playback.chapterNumber`, [see the migration guide](docs/Migration%20Guide.md#now-playing-chapter-number).

#### Navigator

* `NavigatorDelegate.navigator(_:didFailToLoadResourceAt:withError:)` takes an `AnyURL` instead of a `RelativeURL`, to report resources with an absolute HREF. Implementations must be updated or they are no longer called, [see the migration guide](docs/Migration%20Guide.md#resource-loading-errors).
* The `AudioNavigator` is no longer confined to the current resource when playing and seeking:
    * `play()` at the end of a resource plays the next one, or restarts from the beginning of the publication after the last one, instead of doing nothing.
    * `seek(by:)` moves over to the adjacent resources when skipping past the start or the end of the current one, instead of stopping at its bounds.
    * Seeking up to the end of a resource with `seek(to:)` or `seek(by:)` ends it, like playing up to it. `AudioNavigatorDelegate.navigator(_:shouldPlayNextResource:)` is called, and the playback is paused at the end of the resource when it returns `false`.
    * `AudioNavigatorDelegate.navigator(_:shouldPlayNextResource:)` is no longer called after the last resource. Use the new `MediaPlaybackState.ended` to detect the end of the publication, [see the migration guide](docs/Migration%20Guide.md#end-of-the-publication).
* The `PublicationSpeechSynthesizer` picks up its configuration differently:
    * Changing `config` while playing restarts the current utterance with the new configuration, instead of applying it from the next utterance.
    * An utterance whose language has no voice in `Configuration.voices` is spoken with the best voice of its primary language, instead of the default voice of the engine, [see the migration guide](docs/Migration%20Guide.md#text-to-speech-voices).

#### Streamer

* `AudioPublicationManifestAugmentor` is replaced by `AudioMetadataReader`, which reads the metadata of one audio file, [see the migration guide](docs/Migration%20Guide.md#audio-metadata).

### Fixed

#### Shared

* Improved reading local ZIP packages:
    * Seeking in an entry stored without compression no longer reads the entry again from its start.
    * Fixed a crash when reading a corrupted compressed entry.
* Fixed missing items in the table of contents of some PDFs, when their named destinations are declared as dictionaries.

#### Navigator

* Fixed audio interruptions:
    * The TTS pauses when an audio interruption begins, and resumes when it ends.
    * The `AudioNavigator` no longer resumes after an audio interruption if it was paused beforehand.
* Fixed seeking with the `AudioNavigator`:
    * The target of a seek in progress is reported as the current time, instead of the old position until the seek completes.
    * The playback is reported as `.loading` instead of `.paused` during a seek, when it resumes afterwards.
* Fixed several issues in the `EPUBNavigatorViewController`:
    * [#632](https://github.com/readium/swift-toolkit/issues/632) Fixed decorations being duplicated on both pages when a fixed-layout EPUB is displayed as a two-page spread (contributed by [@mvanhorn](https://github.com/readium/swift-toolkit/pull/915)).
    * Fixed a memory leak when quickly turning the pages of a fixed-layout publication (contributed by [@deltakosh](https://github.com/readium/swift-toolkit/pull/917)).
    * Fixed the vertical position of fixed-layout pages with uneven content insets. The pages are now centered on the screen, and moved only as far as needed to stay between the insets.
    * Fixed reflowable EPUBs being displayed as a single column on the iPhone Duo unfolded in landscape, by porting the [responsive columns fix of Readium CSS 1.1.2](https://github.com/readium/css/issues/247).
    * The current locator is now reported as soon as the current page is loaded, instead of waiting for the preloading of adjacent resources.
* Fixed several issues in the `PDFNavigatorViewController`:
    * Fixed the `viewport` including the off-screen pages in paginated mode.
    * Fixed opening on the first page instead of the initial location, when the preferences are submitted while the PDF document is loading.


## [4.0.0-alpha.2] - 2026-09-18

### Added

#### Navigator

* The EPUB navigator supports publications mixing reflowable and fixed-layout resources, rendering each resource according to its own layout.
* New `EPUBNavigatorViewController.Configuration.preferredResourceVariant` to choose which variant of each resource is rendered among its `alternates`, such as the XHTML page or its bitmap fallback.
    * Bitmap resources in the reading order are rendered as fixed-layout, even in a reflowable publication.
* New `EPUBNavigatorDelegate.navigator(_:contentInsetFor:)` to customize the content insets of a spread according to its `EPUBLayout`, for example to add margins only around the reflowable resources of a mixed-layout publication. It takes precedence over `navigatorContentInset(_:)`.
* New `Navigator.readingOrder` property returning the reading order actually rendered by the navigator, which may differ from `publication.readingOrder` when a custom reading order or a resource variant is used.

### Changed

#### Shared

* Converting a `Link` to a `Locator` is now synchronous: `await publication.locate(link)` becomes `publication.locator(for: link)`. The logic moved to `Manifest`, so it is also available as `manifest.locator(for: link)` without a `Publication`.

#### Navigator

* In the EPUB navigator, a fixed-layout resource displayed on its own when spreads are enabled is now centered, unless the publication provides an explicit page position (e.g. `page-spread-left`). It was previously displayed on the left or right half of the viewport, depending on the reading progression.

#### Streamer

* EPUB spine items with a bitmap fallback are no longer swapped with their fallback. The spine item stays in the reading order and the bitmap is available in its `alternates`.
    * This changes the resources rendered by default and the href of the reported locations. Locations saved with the previous version are still restored by the EPUB navigator.
    * Use `EPUBNavigatorViewController.Configuration.preferredResourceVariant = .image` in the EPUB navigator configuration to render the bitmaps like before.

#### LCP

* Opening an LCP publication is no longer delayed by the CRL used to validate its license. The CRL is now downloaded when creating the `LCPService`, and an expired one is refreshed in the background instead of making the user wait for the response.

### Fixed

#### Shared

* [#876](https://github.com/readium/swift-toolkit/issues/876) Fixed a crash (`String index is out of bounds`) in `ContentSearchService` when searching a publication containing characters merging with the surrounding text, such as combining diacritical marks.

#### Navigator

* [#121](https://github.com/readium/swift-toolkit/issues/121) HTML `<audio>` and `<video>` elements are now paused when the resource moves off-screen in the EPUB navigator, rather than continuing to play in the background.
* Fixed the PDF navigator's content being inset by the surrounding safe area (e.g. the navigation bar) on iOS 27.
* [#112](https://github.com/readium/swift-toolkit/issues/112) In the paginated EPUB navigator, horizontal swipes over the top and bottom margins of a reflowable resource now turn the page, instead of skipping to the previous or next resource.

#### Streamer

* [#85](https://github.com/readium/swift-toolkit/issues/85) When an EPUB declares the same metadata with both an EPUB 2 `<meta name=>` tag and an EPUB 3 `<meta property=>` or `<dc:x>` element, the EPUB 3 value now takes precedence and the EPUB 2 one is ignored.

#### LCP

* The CRL used to validate LCP licenses is now checked to be a genuine X.509 CRL before being cached. Networks with a captive portal (e.g. on a plane) could return their login page with a `200 OK` status, which was then cached for seven days and prevented opening LCP publications. An invalid CRL cached by a previous version is now ignored instead of waiting for its expiration.
* [#579](https://github.com/readium/swift-toolkit/issues/579) Streamed LCP audiobooks now start playing almost immediately. Resources encrypted with AES-CBC are decrypted and served in chunks, instead of being fully downloaded and decrypted upfront.


## [4.0.0-alpha.1] - 2026-08-14

### Added

#### Shared

* Content elements now expose `accessibleName`, `accessibleDescription` and `extendedDescription` attributes, computed following a subset of [the W3C accessible name computation](https://www.w3.org/TR/accname-1.2) and [Best Practices for Implementing Extended Descriptions in EPUB](https://daisy.github.io/transitiontoepub/best-practices/extended-desc/ExtendedDescriptionsBestPractices.html). 
* The HTML content iterator now emits inline `<svg>` elements as `SVGContentElement`, with a caption from the enclosing figure's `figcaption`.
* `AudioContentElement` and `VideoContentElement` now expose a `caption` property, filled from the enclosing figure's `figcaption` like images and SVGs already were.

### Changed

* The toolkit is migrated to Swift 6 with strict concurrency checking. All packages compile in the Swift 6 language mode. See [the migration guide](docs/Migration%20Guide.md).
    * The toolkit adopts the `NonisolatedNonsendingByDefault` (SE-0461), `InferIsolatedConformances` and `MemberImportVisibility` upcoming Swift features.

#### Shared

* OPDS models (`Feed`, `Group`, `Facet`, `OpdsMetadata`) are now structs with value semantics.
* `Publication`, `Resource`, `Container` and related types are now `Sendable`. Custom implementations of `Resource`, `Container`, `HTTPClient` or `PublicationService` must be `Sendable` too.
* `Resource.stream()` now cooperates with task cancellation: the built-in resources fail with `ReadError.cancelled` when the surrounding task is cancelled, and custom implementations are expected to do the same.
* `ImageContentElement.caption` and `SVGContentElement.caption` are now strictly the text of the enclosing figure's `figcaption`. Other sources (such as `alt`) contribute to `accessibleName` instead.
* Audio and video content elements now expose accessibility attributes, so the text-to-speech may start speaking their labels.

#### Navigator

* The `Navigator` and `VisualNavigator` protocols and their delegates are now isolated to the main actor.

#### LCP

* `LCPService.init` now requires an explicit `deviceName` parameter. We recommend passing `UIDevice.current.name`. See [the migration guide](docs/Migration%20Guide.md).
* `LCPDialogAuthentication` no longer takes a `sender` view controller. It now presents its passphrase dialog through a new `LCPDialogAuthenticationDelegate` that you implement and retain for the lifetime of the authentication. See [the Readium LCP guide](docs/Guides/Readium%20LCP.md) and [the migration guide](docs/Migration%20Guide.md).

### Removed

* The deprecated `ReadiumAdapterGCDWebServer` and `ReadiumAdapterLCPSQLite` adapter packages have been removed. To keep the LCP data saved with `ReadiumAdapterLCPSQLite`, [see the migration guide](docs/Migration%20Guide.md#migrating-the-lcp-data-from-readium-3x).
* The `ReadiumInternal` package has been removed. Its utilities were internal helpers and are now folded into `ReadiumShared` with `package` visibility. If you imported `ReadiumInternal` directly, remove the import.


## [3.11.0] - 2026-07-17

### Added

#### Navigator

* Added the `AudioSessionManaging` protocol, letting apps provide their own audio session manager instead of the built-in `AudioSession` (contributed by [@svenmeyers89](https://github.com/readium/swift-toolkit/pull/856)).

#### LCP

* `LCPService` has a new `addPassphrase(_:isHashed:userID:provider:)` method to store a passphrase candidate in the repository without opening a license first. Useful to preload a passphrase ahead of time (e.g. from a catalog).
* `LCPClient` has a new `getSupportedLCPProfileURIs()` requirement, letting the toolkit report `LCPError.licenseProfileNotSupported` based on the profiles the embedded liblcp actually supports. Update your `LCPClient` facade to forward `R2LCPClient.getSupportedLCPProfileURIs()` (a default implementation is provided for backward compatibility).

### Changed

#### LCP

* The auto-generated LCP device ID is now stored in the Keychain instead of `UserDefaults`, so it survives an app delete/reinstall and no longer needlessly consumes a license's device-registration slots. Existing IDs are automatically migrated from `UserDefaults`.

### Fixed

#### Shared

* EPUB HREFs that are not percent-encoded but carry a fragment or query (e.g. `chapter one.xhtml#section`, with a space in the filename) now keep their `#fragment`/`?query` instead of encoding the separators into the path. This fixes table of contents and Media Overlays links failing to resolve and navigate in poorly-authored EPUBs.

#### Navigator

* Fixed custom `EditingAction`s sometimes missing from the text-selection menu for double-tap (single word) selections (contributed by [@raphi011](https://github.com/readium/swift-toolkit/pull/822)).
* Fixed memory leak in the `AudioNavigator`.
* [#802](https://github.com/readium/swift-toolkit/issues/802) Fixed fonts declared with `fontFamilyDeclarations` never loading in the EPUB navigator. Font fetches were CORS-gated by WebKit (contributed by [@atani](https://github.com/readium/swift-toolkit/pull/845)).


## [3.10.0] - 2026-06-24

### Changed

#### LCP

* `LCPPassphraseRepository.addPassphrase(_:userID:provider:)` no longer takes a license ID, and `provider` is now optional. A convenience `addPassphrase(_:)` overload is available for storing a passphrase without any associated user or provider.

### Fixed

#### Shared

* ZIP entry names stored with a leading slash (e.g. `/001.jpg`, found in some CBZ comics) are now normalized to relative paths. Previously such entries resolved as absolute-path references against the base URL, causing them to fail.

#### Navigator

* Fixed EPUB footnotes never being detected when tapped, which prevented `EPUBNavigatorDelegate.navigator(_:shouldNavigateToNoteAt:content:referrer:)` from being called and made footnote references navigate to the note's location instead of being handled by the host (contributed by [@raphi011](https://github.com/readium/swift-toolkit/pull/821)).

#### LCP

* [#818](https://github.com/readium/swift-toolkit/issues/818) Repository failures during passphrase lookup (e.g. Keychain access errors) now fall through gracefully to the interactive authentication flow instead of propagating the error.


## [3.9.0] - 2026-05-12

### Added

#### Playground

* New `Playground` iOS app – a minimal SwiftUI sample demonstrating how to use the Readium Swift Toolkit and to test its API.
    * `Recipes/` contains self-contained and explained code you can reuse in your own application.
    * `App/` folder contains the scaffolding (file management, navigation, error handling) needed to run the Playground.

#### Shared

* Added support for SVG covers in `ResourceCoverService`. SVG images can now be used as publication covers and are rendered to bitmaps (contributed by [@grighakobian](https://github.com/readium/swift-toolkit/pull/751)).
* `Publication` has a new experimental `coverData(accepting:)` API that returns the raw bytes and media type of the cover, useful for storing the original cover without re-encoding.
* New `ContentSearchService` implementation of `SearchService` that uses the Content API to search through publication resources.
* PDF publications now support text extraction and search through the [Content](docs/Guides/Content.md) and [Search](docs/Guides/Search.md) APIs.
    * **Note:** TTS support is not yet ready because sentence segmentation needs further refinement.

#### Navigator

* New `ViewportObservingNavigator` protocol, implemented by both the EPUB and PDF navigators, which exposes information about the current visible portion of the publication (e.g. progression and position ranges).
    * The EPUB navigator's `Viewport` type is now a deprecated typealias for `NavigatorViewport`.
* The PDF navigator now calls `VisualNavigatorDelegate.navigator(_:shouldNavigateToLink:)` and `NavigatorDelegate.navigator(_:didJumpTo:)` when the user taps an internal link, matching the behavior of the EPUB navigator.
* The EPUB navigator now populates `PointerEvent.targetElement` when the user taps an image, enabling features such as image zoom. This is an experimental API gated behind `@_spi(ExperimentalTargetElement)`. See [the user guide](docs/Guides/Navigator/EPUB%20Image%20Preview.md) for details (contributed by [@grighakobian](https://github.com/readium/swift-toolkit/pull/747)).

### Removed

* Carthage is no longer a supported distribution method. Please migrate to Swift Package Manager or CocoaPods.

### Deprecated

* `ReadiumAdapterGCDWebServer` is deprecated. The PDF navigator was the last Readium component requiring an HTTP server, and it no longer does. You can remove the `ReadiumAdapterGCDWebServer` dependency from your project.

### Changed

#### Shared

* All public types that parsed or serialized JSON now use the new type-safe `JSONValue` enum instead of `Any` / `[String: Any]`. See [the migration guide](docs/Migration%20Guide.md) for upgrade instructions.

#### Navigator

* The `DirectionalNavigationAdapter`'s policies and animated transitions are now mutable, allowing you to update the adapter's behavior after creation.
* Opening a PDF is now significantly faster: ~99% faster for regular PDFs and ~94% faster for LCP-protected PDFs. Non-protected PDFs no longer have a size cap when loading.
* The PDF navigator no longer requires an HTTP server. See [the migration guide](docs/Migration%20Guide.md) for upgrade instructions.

### Fixed

#### Shared

* Fixed a performance bottleneck in `HTMLResourceContentIterator` (used with TTS and `publication.content()`, for example) where CSS selector generation was O(N²). Selectors are now computed in linear time using a custom generator with parent selector caching.
* Fixed `Publication.coverFitting(maxSize:)` producing incorrectly scaled images with pixel offsets.
* Fixed parsing of URI templates.
    * Fixed `URITemplate` not recognizing `{&...}` (form-style query continuation) expressions.
    * Fixed `URITemplate` expanding a form-style expression (`{?...}` or `{&...}`) to a bare `?` or `&` when none of the listed variables are provided. It now correctly expands to an empty string.
* PDF loading failures caused by memory limits are now reported through the new `ReadError.outOfMemory` case when a PDF resource cannot be loaded into memory safely, instead of crashing.

#### Navigator

* [#737](https://github.com/readium/swift-toolkit/issues/737) Improved page turn animations in the EPUB navigator.
    * Fixed screen glitches when animations are disabled.
    * A slide animation is now used when navigating between adjacent resources.
* The EPUB navigator now reports a continuous `locator.locations.totalProgression` value, interpolated from the actual scroll position within the resource's global progression range. Previously, the value was quantized to the nearest position in the position list.
* Fixed a race condition in `EPUBNavigatorViewController` where rapidly calling `apply(decorations:in:)` for the same group could cause multiple decorations to appear simultaneously.
* [#721](https://github.com/readium/swift-toolkit/issues/721) Fixed position of EPUB decorations when using the paragraph indent preference.
* Fixed the EPUB navigator reverting to the previous EPUB preferences after a screen rotation for previously loaded resources.

#### Streamer

* Fixed parsing of EPUB contributors.
    * Fixed `media:narrator` contributors not being recognized as narrators.
    * Fixed `dc:creator` elements with a known MARC relator role (e.g. `opf:role="trl"`) being incorrectly routed to the `author` collection instead of the role's collection.
    * A known role on a contributor no longer leaks into the `roles` field of the `Contributor` object when it is already expressed by the contributor's collection (e.g. `authors`, `publishers`).


## [3.8.0]

### Added

#### LCP

* New Keychain-based implementations of the LCP license and passphrase repositories: `LCPKeychainLicenseRepository` and `LCPKeychainPassphraseRepository`.
    * Stored securely in the iOS/macOS Keychain.
    * Persist across app reinstalls.
    * Optionally synchronized across devices via iCloud Keychain.

### Changed

#### Navigator

* The EPUB navigator no longer requires an HTTP server. Publication resources are now served directly to the web views using a custom URL scheme handler.
    * The `httpServer` parameter of `EPUBNavigatorViewController` is deprecated and ignored.

### Deprecated

#### Navigator

* `CBZNavigatorViewController` is now deprecated.
    * Open CBZ publications with `EPUBNavigatorViewController` instead, which has more configuration options and preferences.

#### LCP

* `ReadiumAdapterLCPSQLite` is now deprecated in favor of the built-in Keychain repositories. See [the migration guide](docs/Migration%20Guide.md) for instructions.

### Fixed

* Fixed casting of `ResourceProperties`'s `mediaType` (contributed by [@lbeus](https://github.com/readium/swift-toolkit/pull/719)).

#### Navigator

* The first resource of a fixed-layout EPUB is now displayed on its own by default, matching Apple Books behavior.
* Fixed the default spread position for single fixed-layout EPUB spreads that are not the first page.

#### LCP

* Fixed the `print` method consuming copy rights instead of print rights.


## [3.7.0]

### Added

#### Shared

* Added support for JXL (JPEG XL) bitmap images. JXL is decoded natively on iOS 17+.
* `Publication.cover()` now falls back on the first reading order resource if it's a bitmap image and no cover is declared.

#### Navigator

* Support for displaying Divina (image-based publications like CBZ) in the fixed-layout EPUB navigator.
* Bitmap images in the EPUB reading order are now supported as a fixed layout resource.
* Added `offsetFirstPage` preference for fixed-layout EPUBs to control whether the first page is displayed alone or alongside the second page when spreads are enabled.

#### Streamer

* The `ImageParser` now extracts metadata from `ComicInfo.xml` files in CBZ archives.
* EPUB manifest item fallbacks are now exposed as `alternates` in the corresponding `Link`.
* EPUBs with only bitmap images in the spine are now treated as Divina publications with fixed layout.
    * When an EPUB spine item is HTML with a bitmap image fallback (or vice versa), the image is preferred as the primary link.
* Standalone audio files (e.g. MP3) metadata extraction now includes `narrators` (from the composer metadata fields) and merges artist metadata into `authors`, following conventions used by common audiobook tools.

### Changed

* The iOS minimum deployment target is now iOS 15.0.

#### Shared

* Accessibility display strings are now sourced from the [thorium-locales](https://github.com/edrlab/thorium-locales/) repository (instead of W3C's repository). Contributions are welcome on [Weblate](https://hosted.weblate.org/projects/thorium-reader/publication-metadata/).

#### LCP

* The LCP dialog used by `LCPDialogAuthentication` has been redesigned.
    * **Breaking:** The LCP dialog localization string keys have been renamed. If you overrode these strings in your app, you must update them. [See the migration guide](docs/Migration%20Guide.md) for the key mapping.
* LCP localized strings are now sourced from the [thorium-locales](https://github.com/edrlab/thorium-locales/) repository. Contributions are welcome on [Weblate](https://hosted.weblate.org/projects/thorium-reader/readium-lcp/).

### Deprecated

#### Streamer

* The EPUB manifest item `id` attribute is no longer exposed in `Link.properties`.
* Removed title inference based on folder names within image and audio archives. Use the archive's filename instead.

### Fixed

#### Navigator

* PDF documents are now opened off the main thread, preventing UI freezes with large files.
* Fixed providing a custom reading order to the `EPUBNavigatorViewController` (contributed by [@lbeus](https://github.com/readium/swift-toolkit/pull/694)).


## [3.6.0]

### Added

#### Navigator

* Added `DragPointerObserver` to recognize drag gestures with pointer events.
* Added `DirectionalNavigationAdapter.onNavigation` callback to be notified when a navigation action is triggered.
    * This callback is called before executing any navigation action.
    * Useful for hiding UI elements when the user navigates, or implementing analytics.
* Added swipe gesture support for navigating in PDF paginated spread mode.
* Added `fit` preference for fixed-layout publications (PDF and FXL EPUB) to control how pages are scaled within the viewport.
    * In the PDF navigator, it is only effective in scroll mode. Paginated mode always uses `page` fit due to PDFKit limitations.

### Deprecated

#### Navigator

* `PDFNavigatorViewController.scalesDocumentToFit` is now deprecated and non-functional. The navigator always scales the document to fit the viewport.

### Changed

#### Streamer

* Support for asynchronous callbacks with `onCreatePublication` (contributed by [@smoores-dev](https://github.com/readium/swift-toolkit/pull/673)).

#### Navigator

* The `Fit` enum has been redesigned to fit the PDF implementation.
    * **Breaking change:** Update any code using the old `Fit` enum values.
* The fixed-layout navigators (PDF and FXL EPUB)'s content inset behavior has changed:
    * iPhone: Continues to apply window safe area insets (to account for notch/Dynamic Island).
    * iPad/macOS: Now displays edge-to-edge with no automatic safe area insets.
    * You can customize this behavior with `VisualNavigatorDelegate.navigatorContentInset(_:)`.

### Fixed

#### Navigator

* Fixed EPUB fixed-layout spread settings not updating after device rotation when the app was in the background.
* Fixed zoom-to-fit scaling in PDF paginated spread mode when `offsetFirstPage` is enabled.

#### LCP

* Fixed crash when an EPUB resource is declared as LCP-encrypted in the manifest but contains unencrypted data.


## [3.5.0]

### Added

#### Navigator

* Added `VisualNavigatorDelegate.navigatorContentInset(_:)` to customize the content and safe-area insets used by the navigator.
    * By default, the navigator uses the window's `safeAreaInsets`, which can cause content to shift when the status bar is shown or hidden (since those insets change). To avoid this, implement `navigatorContentInset(_:)` and return insets that remain stable across status bar visibility changes — for example, a top inset large enough to accommodate the maximum expected status bar height.
* Added `[TTSVoice].filterByLanguage(_:)` to filter TTS voices by language and region.
* Added `[TTSVoice].sorted()` to sort TTS voices by region, quality, and gender.
* New experimental positioning of EPUB decorations that places highlights behind text to improve legibility with opaque decorations (contributed by [@ddfreiling](https://github.com/readium/swift-toolkit/pull/665)).
    * To opt-in, initialize the `EPUBNavigatorViewController.Configuration` object with `decorationTemplates: HTMLDecorationTemplate.defaultTemplates(alpha: 1.0, experimentalPositioning: true)`.

#### LCP

* Added an initializer parameter for providing a custom device identifier (contributed by [@dewantawsif](https://github.com/readium/swift-toolkit/pull/661)).
    * You must ensure the identifier is unique and stable for the device (persist and reuse across app launches).
    * Recommended: generate an app-scoped UUID and store it securely (e.g., in the Keychain); avoid hardware or advertising identifiers.
* You can use `LCPService.injectLicenseDocument(_:in)` to insert an LCPL into a package, if you downloaded it manually instead of using `LCPService.acquirePublication()`.

### Changed

#### Navigator

* `EPUBNavigatorViewController.Configuration.contentInset` now expects values that already include the safe area insets.
    * If you previously supplied content-only margins, update them to add the safe-area values to preserve the same visible layout.
    * Alternatively, implement `VisualNavigatorDelegate.navigatorContentInset(_:)` to compute and return the full insets (content + safe area), helping avoid layout shifts when system UI (e.g., the status bar) appears or disappears.
* Eloquence and novelty TTS voices are removed from the `PublicationSpeechSynthesizer` API, as they are not a good fit to read publications.

#### LCP

* The LCP License Document is now accessible via `publication.lcpLicense?.license`, even if the license validation fails with a status error or missing passphrase. This is useful for checking the end date of an expired license or renew a license.

### Fixed

#### Navigator

* The safe area insets strategy was adjusted to take into account changes in iOS/iPadOS 26.
* Fixed the lost progression with the EPUB navigator when the application becomes active again after the system terminated the WebKit process.


## [3.4.0]

### Added

#### Navigator

* You can now access the `viewport` property of an `EPUBNavigatorViewController` to obtain information about the visible portion of the publication, including the visible positions and reading order indices.

### Deprecated

#### Shared

* The Presentation Hints properties are deprecated from the Readium Web Publication Manifest models. [See the official documentation](https://readium.org/webpub-manifest/profiles/epub.html#appendix-b---deprecated-properties).

### Changed

#### Streamer

* EPUB series added with Calibre now take precedence over the native EPUB ones in the `belongsToSeries` RWPM property.

### Fixed

#### Streamer

* [#639](https://github.com/readium/swift-toolkit/issues/639) Optimized the opening of really large LCP protected publications.

#### Navigator

* [#70](https://github.com/readium/swift-toolkit/issues/70) Fixed restoring the reading progression with RTL EPUB.
* EPUB vertical text in scrolling mode:
    * [#556](https://github.com/readium/swift-toolkit/issues/556) Fixed reporting and restoring the reading progression.
    * Added support for decorations (highlights).
* [#635](https://github.com/readium/swift-toolkit/issues/635) Fixed overlapping FXL pages in landscape orientation.


## [3.3.0]

### Added

#### Shared

* Implementation of the [W3C Accessibility Metadata Display Guide](https://w3c.github.io/publ-a11y/a11y-meta-display-guide/2.0/guidelines/) specification to facilitate displaying accessibility metadata to users. [See the dedicated user guide](docs/Guides/Accessibility.md).
* Support for starting from a progression in the HTML content iterator.
* New link `rels` in the `readingOrder` and EPUB `landmarks` to mark:
    * `cover`: the title page
    * `contents`: the table of contents
    * `start`: the first actual chapter

#### Navigator

* A new `InputObserving` API has been added to enable more flexible gesture recognition and support for mouse pointers. [See the dedicated user guide](docs/Guides/Navigator/Input.md).

#### Streamer

* The EPUB 2 `<guide>` element is now parsed into the RWPM `landmarks` subcollection when no EPUB 3 `landmarks` navigation document is declared.

#### LCP

* A brand new LCP authentication dialog for SwiftUI applications. [See the accompanying user guide](docs/Guides/Readium%20LCP.md).

### Fixed

#### Navigator

* Fixed several issues with the EPUB navigator cursor and pointer events.
    * Fixed the cursor shape on iPadOS when using a physical trackpad or mouse.
    * Fixed multiple tap events broadcasted while running on macOS.
* [#449](https://github.com/readium/swift-toolkit/issues/449) Fixed misaligned EPUB navigator when it does not span the full screen width.


## [3.2.0]

### Added

#### Shared

* Support for [W3C's Text & data mining Reservation Protocol](https://www.w3.org/community/reports/tdmrep/CG-FINAL-tdmrep-20240510/) in our metadata models.
* Support for [accessibility exemption metadata](https://readium.org/webpub-manifest/contexts/default/#exemption), which allows content creators to identify publications that do not meet conformance requirements but fall under exemptions in a given juridiction.
* Support for [EPUB Accessibility 1.1](https://www.w3.org/TR/epub-a11y-11/) conformance profiles.

#### LCP

* Support for streaming an LCP-protected publication from its License Document (LCPL). [Take a look at the LCP guide for more information](docs/Guides/Readium%20LCP.md#streaming-an-lcp-protected-package).

### Changed

#### Shared

* The `absoluteURL` and `relativeURL` extensions on `URLConvertible` were removed as they conflict with the native `URL.absoluteURL`.
    * If you were using them, you can for example still use `anyURL.absoluteURL` instead.
* [go-toolkit#92](https://github.com/readium/go-toolkit/issues/92) The accessibility feature `printPageNumbers` is deprecated in favor of `pageNavigation`.

#### Streamer

* A `self` link is not required anymore when parsing a RWPM.

### Fixed

#### Navigator

* Fixed going to a link containing a fragment in the PDF navigator, for example from the table of contents.


## [3.1.0]

### Added

#### Shared

* Support for streaming ZIP packages over HTTP. This lets you open a remote EPUB, audiobook, or any other ZIP-based publication without needing to download it first.

### Deprecated

* The `close()` and `Closeable` APIs are now deprecated. Resources are automatically released upon `deinit`, which aligns better with Swift.

### Fixed

#### LCP

* Fixed a regression that caused some LCP passphrases to no longer match the protected publication.

#### Navigator

* Fixed race condition when calling `submitPreferences()` before the EPUB navigator is fully initialized.


## [3.0.0-beta.2]

* The Readium Swift toolkit now requires a minimum of iOS 13.4.
* All the libraries are now available on a dedicated [Readium CocoaPods Specs repository](https://github.com/readium/podspecs). Take a look at [the migration guide](docs/Migration%20Guide.md) to migrate.

### Added

#### Navigator

* The `EPUBNavigatorViewController.Configuration.disablePageTurnsWhileScrolling` property disables horizontal swipes for navigating to previous or next resources when scroll mode is enabled. When set to `true`, you must implement your own mechanism to move to the next resource (contributed by [@alecdhansen](https://github.com/readium/swift-toolkit/pull/531)).

### Changed

#### Shared

* The default `ZIPArchiveOpener` is now using ZIPFoundation instead of Minizip, with improved performances when reading ranges of `stored` ZIP entries.
* Improvements in the HTTP client:
    * The `consume` closure of `HTTPClient.stream()` can now return an error to abort the HTTP request.
    * `HTTPError` has been refactored for improved type safety and a clearer separation of connection errors versus HTTP errors.
    * `DefaultHTTPClient` no longer automatically restarts a failed `HEAD` request as a `GET` to retrieve the response body. If you relied on this behavior, you can implement it using a custom `DefaultHTTPClientDelegate.httpClient(_:recoverRequest:fromError:)`.

### Fixed

#### Shared

* Fixed a crash using `HTTPClient.download()` when the device storage is full.

#### Navigator

* [#509](https://github.com/readium/swift-toolkit/issues/509) Removed the "Copy Link with Highlight" and "Writing Tools" EPUB editing actions on newer devices.

#### OPDS

* Fixed a data race in the OPDS 1 parser.


## [3.0.0-beta.1]

### Added

#### Shared

* `TableOfContentsService` can now be used to customize the computation of `publication.tableOfContents()`.

#### LCP

* The table of contents of an LCP-protected PDF is now extracted directly from the PDF if the `tableOfContents` property in `manifest.json` is empty.

### Fixed

* [#489](https://github.com/readium/swift-toolkit/issues/489) Fix crash related to Fuzi when compiling with Xcode 16 in release mode.

#### Navigator

* [#502](https://github.com/readium/swift-toolkit/issues/502) Fixed accessibility editing actions on iOS 18.


## [3.0.0-alpha.3]

### Fixed

#### Navigator

* [#459](https://github.com/readium/swift-toolkit/issues/459) Fixed the stack overflow issue that occurred when running the text-to-speech on an EPUB file with many empty resources.
* [#490](https://github.com/readium/swift-toolkit/issues/490) Fixed issue loading fixed-layout EPUBs.


## [3.0.0-alpha.2]

### Added

#### Streamer

* Support for standalone audio files and their metadata (contributed by [@domkm](https://github.com/readium/swift-toolkit/pull/414)).

### Changed

* The Readium Swift toolkit now requires a minimum of iOS 13.
* Plenty of completion-based APIs were changed to use `async` functions instead.

#### Shared

* A new `Format` type was introduced to augment `MediaType` with more precise information about the format specifications of an `Asset`.
* `Fetcher` was replaced with a simpler `Container` type.
* `PublicationAsset` was replaced by `Asset`, which contains a `Format` and access to the underlying `Container` or `Resource`.
* The `ResourceError` hierarchy was revamped and simplified (see `ReadError`). Now it is your responsibility to provide a localized user message for each error case.
* The `Link` property key for archive-based publication assets (e.g. an EPUB/ZIP) is now `https://readium.org/webpub-manifest/properties#archive` instead of `archive`.
* The API of `HTTPServer` slightly changed to be more future-proof.

#### Streamer

* The `Streamer` object was deprecated in favor of smaller segregated APIs: `AssetRetriever` and `PublicationOpener`. 

#### Navigator

* EPUB: The `scroll` preference is now forced to `true` when rendering vertical text (e.g. CJK vertical). [See this discussion for the rationale](https://github.com/readium/swift-toolkit/discussions/370).

#### LCP

* The Readium LCP persistence layer was extracted to allow applications to provide their own implementations. Take a look at [the migration guide](docs/Migration%20Guide.md) for guidance.

### Fixed

#### Navigator

* Optimized scrolling to an EPUB text-based locator if it contains a CSS selector.
* The first resource of a fixed-layout EPUB is now displayed on its own when spreads are enabled and the author has not set a `page-spread-*` property. This is the default behavior in major reading apps like Apple Books.
* [#471](https://github.com/readium/swift-toolkit/issues/471) EPUB: Fixed reporting the current location when submitting new preferences.


## [3.0.0-alpha.1]

### Changed

* The `R2Shared`, `R2Streamer` and `R2Navigator` packages are now called `ReadiumShared`, `ReadiumStreamer` and `ReadiumNavigator`.
* Many APIs now expect one of the new URL types (`RelativeURL`, `AbsoluteURL`, `HTTPURL` and `FileURL`). This is helpful because:
    * It validates at compile time that we provide a URL that is supported.
    * The API's capabilities are better documented, e.g. a download API could look like this : `download(url: HTTPURL) -> FileURL`. 

#### Shared

* `Link` and `Locator`'s `href` are normalized as valid URLs to improve interoperability with the Readium Web toolkits.
   * **You MUST migrate your database if you were persisting HREFs and Locators**. Take a look at [the migration guide](docs/Migration%20Guide.md) for guidance.
* Links are not resolved to the `self` URL of a manifest anymore. However, you can still normalize the HREFs yourselves by calling `Manifest.normalizeHREFsToSelf()`.
* `Publication.localizedTitle` is now optional, as we cannot guarantee a publication will always have a title.


## [2.7.4]

### Fixed

* [#489](https://github.com/readium/swift-toolkit/issues/489) Fix crash related to Fuzi when compiling with Xcode 16 in release mode.

#### Navigator

* [#502](https://github.com/readium/swift-toolkit/issues/502) Fixed accessibility editing actions on iOS 18.


## [2.7.3]

### Fixed

* [#483](https://github.com/readium/swift-toolkit/issues/483) Fixed build on Xcode 16.


## [2.7.2]

### Fixed

#### Shared

* [#444](https://github.com/readium/swift-toolkit/issues/444) Fixed resolving titles of search results when the table of contents items contain fragment identifiers.

#### Navigator

* [#428](https://github.com/readium/swift-toolkit/issues/428) Fixed crash with the `share` editing action on iOS 17.
* [#428](https://github.com/readium/swift-toolkit/issues/428) Fixed showing look up and translate editing actions on iOS 17.


## [2.7.1]

### Added

* [#417](https://github.com/readium/swift-toolkit/issues/417) Support for the new 2.x LCP Profiles.


## [2.7.0]

### Added

#### Shared

* You can now use `DefaultHTTPClientDelegate.httpClient(_:request:didReceive:completion:)` to handle authentication challenges (e.g. Basic) with `DefaultHTTPClient`.

#### Navigator

* The `AudioNavigator` API has been promoted to stable and ships with a new Preferences API.
* The new `NavigatorDelegate.didFailToLoadResourceAt(_:didFailToLoadResourceAt:withError:)` delegate API notifies when an error occurs while loading a publication resource (contributed by [@ettore](https://github.com/readium/swift-toolkit/pull/400)).

### Fixed

* [#390](https://github.com/readium/swift-toolkit/issues/390) Fixed logger not logging above the minimum severity level (contributed by [@ettore](https://github.com/readium/swift-toolkit/pull/391)).

#### Navigator

* From iOS 13 to 15, PDF text selection is disabled on protected publications disabling the **Copy** editing action.
* The **Share** editing action is disabled for any protected publication.
* Fixed starting the TTS from the current EPUB position.
* [#396](https://github.com/readium/swift-toolkit/issues/396) Ensure we stop the activity indicator when an EPUB resource fails to load correctly (contributed by [@ettore](https://github.com/readium/swift-toolkit/pull/397)).

#### Streamer

* [#399](https://github.com/readium/swift-toolkit/discussions/399) Zipped Audio Books and standalone audio files are now recognized.


## [2.6.1]

### Added

#### Navigator

* You can now customize the playback refresh rate of `_AudiobookNavigator` in its configuration.
* The EPUB navigator automatically moves to the next resource when VoiceOver reaches the end of the current one.

### Changed

#### Navigator

* You should not subclass `PDFNavigatorViewController` anymore. If you need to override `setupPDFView`, you can do so by implementing the `PDFNavigatorDelegate` protocol.

### Fixed

#### Shared

* Zipped Audio Book archives are now detected even if they contain bitmap entries.

#### Navigator

* [#344](https://github.com/readium/swift-toolkit/issues/344) EPUB: Fixed lost position when rotating quickly the screen several times.
* [#350](https://github.com/readium/swift-toolkit/discussions/350) Restore the ability to subclass the `PDFNavigatorViewController`.
* Fixed activating the scroll mode when VoiceOver is enabled in the EPUB navigator.


## [2.6.0]

* Support for Xcode 15.

### Added

#### Navigator

* The `PublicationSpeechSynthesizer` (TTS) now supports background playback by default.
    * You will need to enable the **Audio Background Mode** in your app's build info.
* Support for non-linear EPUB resources with an opt-in in reading apps (contributed by @chrfalch in [#332](https://github.com/readium/swift-toolkit/pull/332) and [#331](https://github.com/readium/swift-toolkit/pull/331)).
    1. Override loading non-linear resources with `VisualNavigatorDelegate.navigator(_:shouldNavigateToLink:)`.
    2. Present a new `EPUBNavigatorViewController` by providing a custom `readingOrder` with only this resource to the constructor.

### Fixed

#### Navigator

* Improved performance when adding hundreds of HTML decorations at once.
* Fixed broadcasting the `PublicationSpeechSynthesizer` with AirPlay when the screen is locked.

### Changed

#### Navigator

* `AudioSession` and `NowPlayingInfo` are now stable!
* You need to provide the configuration of the Audio Session to the constructor of `PublicationSpeechSynthesizer`, instead of `AVTTSEngine`.


## [2.5.1]

* The Readium toolkit now requires iOS 11.0+.

### Added

#### Navigator

* The `auto` spread setting is now available for fixed-layout EPUBs. It will display two pages in landscape and a single one in portrait.

#### Streamer

* The EPUB content iterator now returns `audio` and `video` elements and fill in the `progression` and `totalProgression` locator properties.

### Changed

#### Navigator

* `EPUBNavigatorViewController.firstVisibleElementLocator()` now returns the first *block* element that is visible on the screen, even if it starts on previous pages.
    * This is used to make sure the user will not miss any context when restoring a TTS session in the middle of a resource.

### Fixed

#### Navigator

* Fixed the PDF `auto` spread setting and scaling pages when rotating the screen.
* Fixed navigating to the first chapter of an audiobook with a single resource (contributed by [@grighakobian](https://github.com/readium/swift-toolkit/pull/292)).
* Prevent auto-playing videos in EPUB publications.
* Fixed various memory leaks and data races.
* The `WKWebView` is now inspectable again with Safari starting from iOS 16.4.
* Fixed crash in the `PublicationSpeechSynthesizer` when closing the navigator without stopping it first.
* Fixed pausing the `PublicationSpeechSynthesizer` right before starting the utterance.
* Fixed the audio session kept opened while the app is in the background and paused.
* Fixed the **Attribute dir redefined** error when the EPUB resource already has a `dir` attribute.
* [#309](https://github.com/readium/swift-toolkit/issues/309) Fixed restoring the EPUB location when the application was killed in the background (contributed by [@triin-ko](https://github.com/readium/swift-toolkit/pull/311)).

#### Streamer

* Fix issue with the TTS starting from the beginning of the chapter instead of the current position.


## [2.5.0]

### Added

#### Streamer

* Positions computation, TTS and search is now enabled for Readium Web Publications conforming to the [EPUB profile](https://readium.org/webpub-manifest/profiles/epub.html).

#### Navigator

* New `VisualNavigatorDelegate` APIs to handle keyboard events (contributed by [@lukeslu](https://github.com/readium/swift-toolkit/pull/267)).
    * This can be used to turn pages with the arrow keys, for example.
* [Support for custom fonts with the EPUB navigator](docs/Guides/Navigator/EPUB%20Fonts.md).
* A brand new user preferences API for configuring the EPUB and PDF Navigators. This new API is easier and safer to use. To learn how to integrate it in your app, [please refer to the user guide](docs/Guides/Navigator/Preferences.md) and [migration guide](docs/Migration%20Guide.md).
    * New EPUB user preferences:
        * `fontWeight` - Base text font weight.
        * `textNormalization` - Normalize font style, weight and variants, which improves accessibility.
        * `imageFilter` - Filter applied to images in dark theme (darken, invert colors)
        * `language` - Language of the publication content.
        * `readingProgression` - Direction of the reading progression across resources, e.g. RTL.
        * `typeScale` - Scale applied to all element font sizes.
        * `paragraphIndent` - Text indentation for paragraphs.
        * `paragraphSpacing` - Vertical margins for paragraphs.
        * `hyphens` - Enable hyphenation.
        * `ligatures` - Enable ligatures in Arabic.
    * New PDF user preferences:
        * `backgroundColor` - Background color behind the document pages.
        * `offsetFirstPage` - Indicate if the first page should be displayed in its own spread.
        * `pageSpacing` - Spacing between pages in points.
        * `readingProgression` - Direction of the reading progression across resources, e.g. RTL.
        * `scrollAxis` - Scrolling direction when `scroll` is enabled.
        * `scroll` - Indicate if pages should be handled using scrolling instead of pagination.
        * `spread` - Enable dual-page mode.
        * `visibleScrollbar` - Indicate whether the scrollbar should be visible while scrolling.
* The new `DirectionalNavigationAdapter` component helps you to turn pages with the arrows and space keyboard keys or taps on the edge of the screen.

### Deprecated

#### Streamer

* `PublicationServer` is deprecated. See the [the migration guide](docs/Migration%20Guide.md#2.5.0) to migrate the HTTP server.

#### Navigator

* The EPUB `UserSettings` component is deprecated and replaced by the new Preferences API. [Take a look at the user guide](docs/Guides/Navigator%20Preferences.md) and [migration guide](docs/Migration%20Guide.md).

### Changed

#### Navigator

* The `define` editing action replaces `lookup` on iOS 16+. When enabled, it will show both the "Look Up" and "Search Web" menu items.
* Prevent navigation in the EPUB while it is being loaded.

### Fixed

#### Navigator

* Fixed a race condition issue with the `AVTTSEngine`, when pausing utterances.
* Fixed crash with `PublicationSpeechSynthesizer`, when the currently played word cannot be resolved.
* Fixed EPUB tap event sent twice when using a mouse (e.g. on Apple Silicon or with a mouse on an iPad).


## [2.4.0]

### Added

#### Shared

* Support for the accessibility metadata in RWPM per [Schema.org Accessibility Properties for Discoverability Vocabulary](https://www.w3.org/2021/a11y-discov-vocab/latest/).
* [Extract the raw content (text, images, etc.) of a publication](docs/Guides/Content.md).

#### Navigator

* [A brand new text-to-speech implementation](docs/Guides/TTS.md).

#### Streamer

* Parse EPUB accessibility metadata ([see documentation](https://readium.org/architecture/streamer/parser/a11y-metadata-parsing)).

### Deprecated

#### Shared

* `Locator(link: Link)` is deprecated as it may create an incorrect `Locator` if the link `type` is missing.
    * Use `publication.locate(Link)` instead.

### Fixed

* [#244](https://github.com/readium/swift-toolkit/issues/244) Fixed build with Xcode 14 and Carthage/CocoaPods.

#### Navigator

* Fixed memory leaks in the EPUB and PDF navigators.
* [#61](https://github.com/readium/swift-toolkit/issues/61) Fixed serving EPUB resources when the HREF contains an anchor or query parameters.
* Performance issue with EPUB fixed-layout when spreads are enabled.
* Disable scrolling in EPUB fixed-layout resources, in case the viewport is incorrectly set.
* Fix vertically bouncing EPUB resources in iOS 16.

#### Streamer

* Fixed memory leak in the `PublicationServer`.

#### LCP

* The LCP authentication dialog is now fully localized and supports Dark Mode (contributed by [@openm1nd](https://github.com/readium/swift-toolkit/pull/50)).


## [2.3.0]

### Added

#### Shared

* Get the sanitized `Locator` text ready for user display with `locator.text.sanitized()`.
* A new `Publication.conforms(to:)` API to identify the profile of a publication.
* Support for the [`conformsTo` RWPM metadata](https://github.com/readium/webpub-manifest/issues/65), to identify the profile of a `Publication`.
* Support for right-to-left PDF documents by extracting the reading progression from the `ViewerPreferences/Direction` metadata.
* HTTP client:
    * A new `HTTPClient.download()` API to download HTTP resources to a temporary location.
    * `HTTPRequest` and `DefaultHTTPClient` take an optional `userAgent` property to customize the user agent. 

#### Navigator

* The new `NavigatorDelegate.navigator(_:didJumpTo:)` API is called every time the navigator jumps to an explicit location, which might break the linear reading progression.
    * For example, it is called when clicking on internal links or programmatically calling `Navigator.go(to:)`, but not when turning pages.
    * You can use this callback to implement a navigation history by differentiating between continuous and discontinuous moves.

### Deprecated

#### Shared

* `Publication.format` is now deprecated in favor of the new `Publication.conforms(to:)` API which is more accurate.
    * For example, replace `publication.format == .epub` with `publication.conforms(to: .epub)` before opening a publication with the `EPUBNavigatorViewController`.

### Changed

#### LCP

* The `LCPService` now uses a provided `HTTPClient` instance for all HTTP requests.

### Fixed

#### Navigator

* [#14](https://github.com/readium/swift-toolkit/issues/14) Backward compatibility (iOS 10+) of JavaScript files is now handled with Babel.
* Throttle the reload of EPUB spreads to avoid losing the position when the reader gets back to the foreground.

#### LCP

* Fixed the notification of acquisition progress.


## 2.2.0

### Added

#### Shared

* Support for Paragraph Margins user setting.

#### Navigator

* A new `translate` EPUB and PDF editing action is available for iOS 15.

### Fixed

#### Shared

* Improved performances of the search service used with EPUB.

#### Navigator

* Fixed turning pages of an EPUB reflowable resource with an odd number of columns. A virtual blank trailing column is appended to the resource when displayed as two columns.

## 2.1.1

### Fixed

#### LCP

* Fix crash using the default `LCPDialogViewController` with CocoaPods.


## 2.1.0

### Added

* Support for Swift Package Manager (contributed by [@stevenzeck](https://github.com/stevenzeck)).

#### Shared

* (*alpha*) A new Publication `SearchService` to search through the resources' content with a default implementation `StringSearchService`.
* `Link` objects from archive-based publication assets (e.g. an EPUB/ZIP) have additional properties for entry metadata.
    ```json
    "properties" {
        "archive": {
            "entryLength": 8273,
            "isEntryCompressed": true
        }
    }
    ```
* New `UserProperties.removeProperty(forReference:)` API to remove unwanted Readium CSS properties (contributed by [@ettore](https://github.com/readium/r2-shared-swift/pull/157)).

#### Navigator

* EPUB navigator:
    * The EPUB navigator is now able to navigate to a `Locator` using its `text` context. This is useful for search results or highlights missing precise locations.
    * New `EPUBNavigatorViewController.evaluateJavaScript()` API to run a JavaScript on the currently visible HTML resource.
    * New `userSettings` property for `EPUBNavigatorViewController.Configuration` to set the default user settings values (contributed by [@ettore](https://github.com/readium/r2-navigator-swift/pull/191)).
    * You can provide custom editing actions for the text selection menu (contributed by [@cbaltzer](https://github.com/readium/r2-navigator-swift/pull/181)).
        1. Create a custom action with, for example: `EditingAction(title: "Highlight", action: #selector(highlight:))`
        2. Then, implement the selector in one of your classes in the responder chain. Typically, in the `UIViewController` wrapping the navigator view controller.
        ```swift
        class EPUBViewController: UIViewController {
            init(publication: Publication) {
                var config = EPUBNavigatorViewController.Configuration()
                config.editingActions.append(EditingAction(title: "Highlight", action: #selector(highlight)))
                let navigator = EPUBNavigatorViewController(publication: publication, config: config)
            }

            @objc func highlight(_ sender: Any) {}
        }
        ```
* New `SelectableNavigator` protocol for navigators supporting user selection.
    * Get or clear the current selection.
    * Implement `navigator(_:canPerformAction:for:)` to validate each editing action for the current selection. For example, to make sure the selected text is not too large for a definition look up.
    * Implement `navigator(_:shouldShowMenuForSelection:)` to override the default edit menu (`UIMenuController`) with a custom selection pop-up.
* (*alpha*) Support for the [Decorator API](https://github.com/readium/architecture/pull/160) to draw user interface elements over a publication's content.
    * This can be used to render highlights over a text selection, for example.
    * For now, only the EPUB navigator implements `DecorableNavigator`. You can implement custom decoration styles with `HTMLDecorationTemplate`.
* (*alpha*) A new navigator for audiobooks.
  * The navigator is chromeless, so you will need to provide your own user interface.

### Deprecated

#### Navigator

* Removed `navigator(_:userContentController:didReceive:)` which is actually not needed since you can provide your own `WKScriptMessageHandler` to `WKUserContentController`.

### Changed

#### Streamer

* The default EPUB positions service now uses the archive entry length when available. [This is similar to how Adobe RMSDK generates page numbers](https://github.com/readium/architecture/issues/123).
    * To use the former strategy, create the `Streamer` with: `Streamer(parsers: [EPUBParser(reflowablePositionsStrategy: .originalLength(pageLength: 1024))])`

### Fixed

#### Streamer

* [#208](https://github.com/readium/r2-streamer-swift/issues/208) Crash when reading obfuscated EPUB resources with an empty publication identifier.

#### Navigator

* Fixed receiving `EPUBNavigatorDelegate.navigator(_:setupUserScripts:)` for the first web view.
* [r2-testapp-swift#343](https://github.com/readium/r2-testapp-swift/issues/343) Fixed hiding "Share" editing action (contributed by [@rocxteady](https://github.com/readium/r2-navigator-swift/pull/149)).


## 2.0.1

### Fixed

#### Shared

* [#139](https://github.com/readium/r2-shared-swift/pull/139) Compile error with Xcode 12.4


## 2.0.0

### Deprecated

* All APIs deprecated in previous versions are now unavailable.

#### Shared

* `DownloadSession` is deprecated and will be removed in the next major version. Please migrate to your own download solution.


## 2.0.0-beta.2

### Added

#### Shared

* `Resource` has a new API to perform progressive asynchronous reads. This is useful when streaming a resource.
* `HTTPFetcher` is a new publication fetcher able to serve remote resources through HTTP.
    * The actual HTTP requests are performed with an instance of `HTTPClient`.
* `HTTPClient` is a new protocol exposing a high level API to perform HTTP requests.
    * It supports simple fetches but also progressive downloads.
    * `DefaultHTTPClient` is an implementation of `HTTPClient` using standard `URLSession` APIs. You can use its delegate to customize how requests are created and even recover from errors, e.g. to implement Authentication for OPDS.
    * You can provide your own implementation of `HTTPClient` to Readium APIs if you prefer to use a third-party networking library.
* `PublicationServiceContext` now holds a weak reference to the parent `Publication`. This can be used to access other services from a given `PublicationService` implementation.
* The default `LocatorService` implementation can be used to get a `Locator` from a global progression in the publication.
    * `publication.locate(progression: 0.5)`

#### Streamer

* `Streamer` takes a new optional `HTTPClient` dependency to handle HTTP requests.

#### Navigator

* New `EPUBNavigatorDelegate` APIs to inject custom JavaScript.
  * Override `navigator(_:setupUserScripts:)` to register additional user script to the `WKUserContentController` of each web view.
  * Override `navigator(_:userContentController:didReceive:)` to receive callbacks from your scripts.

### Changed

#### Shared

* The `Archive` API now supports resource ownership at the entry level.
    * The default ZIP implementation takes advantage of this by opening a new ZIP stream for each resource to be served. This improves performances and memory safety.

#### Streamer

* The HTTP server now requests that publication resources are not cached by browsers.
  * Caching poses a security risk for protected publications.

#### LCP

* We removed the dependency to the private `R2LCPClient.framework`, which means:
    * Now `r2-lcp-swift` works as a Carthage dependency, no need to use a submodule anymore.
    * You do not need to modify `r2-lcp-swift`'s `Cartfile` anymore to add the private `liblcp` dependency.
    * However, you must provide a facade to `LCPService` (see [README](README.md) for an example implementation).
* The Renew Loan API got revamped to better support renewal through a web page.
    * You will need to implement `LCPRenewDelegate` to coordinate the UX interaction.
    * Readium ships with a default implementation `LCPDefaultRenewDelegate` to handle web page renewal with `SFSafariViewController`.

### Fixed

#### Shared

* Improved performances when reading consecutive ranges of a deflated ZIP entry.
* HREF normalization when a resource path contains special characters.

#### Navigator

* Optimized performances of preloaded EPUB resources.

#### LCP

* Fixed really slow opening of large PDF documents.


## 2.0.0-beta.1

### Added

#### Shared

* `PublicationAsset` is a new protocol which can be used to open a publication from various medium, such as a file, a remote URL or a custom source.
  * `File` was replaced by `FileAsset`, which implements `PublicationAsset`.

### Changed

#### Shared

* `Format` got merged into `MediaType`, to simplify the media type APIs.
  * You can use `MediaType.of()` to sniff the type of a file or bytes.
  * `MediaType` has now optional `name` and `fileExtension` properties.
  * Some publication formats can be represented by several media type aliases. Using `mediaType.canonicalized` will give you the canonical media type to use, for example when persisting the file type in a database. All Readium APIs are already returning canonical media types, so it only matters if you create a `MediaType` yourself from its string representation.
* `ContentLayout` is deprecated, use `publication.metadata.effectiveReadingProgression` to determine the reading progression of a publication instead.

#### Streamer

* `Streamer` is now expecting a `PublicationAsset` instead of a `File`. You can create custom implementations of
`PublicationAsset` to open a publication from different medium, such as a file, a remote URL, in-memory bytes, etc.
  * `FileAsset` can be used to replace `File` and provides the same behavior.

### Fixed

#### Navigator

* EPUBs declaring multiple languages were laid out from right to left if the first language had an RTL reading
progression. Now if no reading progression is set, the `effectiveReadingProgression` will be LTR.


## 2.0.0-alpha.2

### Added

#### Shared

* The [Publication Services API](https://readium.org/architecture/proposals/004-publication-helpers-services) allows to extend a `Publication` with custom implementations of known services. This version ships with a few predefined services:
  * `PositionsService` provides a list of discrete locations in the publication, no matter what the original format is.
  * `CoverService` provides an easy access to a bitmap version of the publication cover.
* The [Composite Fetcher API](https://readium.org/architecture/proposals/002-composite-fetcher-api) can be used to extend the way publication resources are accessed.
* Support for exploded directories for any archive-based publication format.
* [Content Protection](https://readium.org/architecture/proposals/006-content-protection) handles DRM and other format-specific protections in a more systematic way.
  * LCP now ships an `LCPContentProtection` implementation to be plugged into the `Streamer`.
  * You can add custom `ContentProtection` implementations to support other DRMs by providing an instance to the `Streamer`.
* A new `LinkRelation` type to represent link relations, instead of using raw strings.
  * This will improve code safety through type checking and enable code completion.
  * Since `LinkRelation` conforms to `ExpressibleByStringLiteral`, you can continue using raw strings in the API. However, migrating your code is recommended, e.g. `links.first(withRel: .cover)`.
  * Known link relations (including from OPDS specifications) are available under the `LinkRelation` namespace. You can easily add custom relations to the namespace by declaring `static` properties in a `LinkRelation` extension.

#### Streamer

* [Streamer API](https://readium.org/architecture/proposals/005-streamer-api) offers a simple interface to parse a publication and replace standalone parsers.
* A generic `ImageParser` for bitmap-based archives (CBZ or exploded directories) and single image files.
* A generic `AudioParser` for audio-based archives (Zipped Audio Book or exploded directories) and single audio files.

#### Navigator

* Support for the new `Publication` model using the [Content Protection](https://readium.org/architecture/proposals/006-content-protection) for DRM rights and the [Fetcher](https://readium.org/architecture/proposals/002-composite-fetcher-api) for resource access.
  * This replaces the `Container` and `DRMLicense` objects which were needed by the navigator before.

#### LCP

* LCP implementation of the [Content Protection API](https://readium.org/architecture/proposals/006-content-protection) to work with the new [Streamer API](https://readium.org/architecture/proposals/005-streamer-api).
  * It is highly recommended that you upgrade to the new `Streamer` API to open publications, which will simplify DRM unlocking.
* Two default implementations of `LCPAuthenticating`:
  * `LCPDialogAuthentication` to prompt the user for its passphrase with the official LCP dialog.
  * `LCPPassphraseAuthentication` to provide directly a passphrase, pulled for example from a database or a web service.
* `LCPService.acquirePublication()` is a new API to acquire a publication from a standalone license. Compared to the former `importPublication()`:
  * It doesn't require the passphrase, to allow bulk imports.
  * It can be cancelled by calling `cancel()` on the returned `LCPAcquisition` object.
* `LCPService.isLCPProtected()` provides a way to check if a file is protected with LCP.

### Changed

#### Shared

* [The `Publication` and `Container` types were merged together](https://readium.org/architecture/proposals/003-publication-encapsulation) to offer a single interface to a publication's resources.
  * Use `publication.get()` to read the content of a resource, such as the cover. It will automatically be decrypted if a `ContentProtection` was attached to the `Publication`.

#### Streamer

* `Container` and `ContentFilters` were replaced by a shared implementation of a [`Fetcher`](https://readium.org/architecture/proposals/002-composite-fetcher-api).
* `PDFFileParser` was replaced in favor of a shared `PDFDocument` protocol. This version ships with two implementations using PDFKit and CoreGraphics.

#### LCP

* `LCPAuthenticating` is now provided with more information and you will need to update your implementation.

### Fixed

#### Streamer

* Deobfuscating ranges of EPUB resources.

#### Navigator

* Layout of right-to–left EPUB.
* [Various EPUB navigation issues](https://github.com/readium/r2-navigator-swift/pull/142):
  * Prevent breaking initial location when calling `updateUserSettings` too soon.
  * Fix weird scrolling behavior when double tapping on the edges to turn pages.
  * Don't send intermediate incorrect locators when loading a pending locator.
* Optimize positions calculation for LCP protected PDF.

#### LCP

* [Decrypting resources in some edge cases](https://github.com/readium/r2-lcp-swift/pull/94).


## 2.0.0-alpha.1

### Added

#### Shared

* The new [Format API](https://readium.org/architecture/proposals/001-format-api.md) simplifies the detection of file formats, including known publication formats such as EPUB and PDF.
  * [A format can be "sniffed"](https://readium.org/architecture/proposals/001-format-api.md#sniffing-the-format-of-raw-bytes) from files, raw bytes or even HTTP responses.
  * Reading apps are welcome to [extend the API with custom formats](https://readium.org/architecture/proposals/001-format-api.md#supporting-a-custom-format).
  * Using `Link.mediaType?.matches()` is now recommended [to safely check the type of a resource](https://readium.org/architecture/proposals/001-format-api.md#mediatype-class).
  * [More details about the Swift implementation can be found in the pull request.](https://github.com/readium/r2-shared-swift/pull/88)
* In `Publication` shared models:
  * [Presentation Hints](https://readium.org/webpub-manifest/extensions/presentation.html) and [HTML Locations](https://readium.org/architecture/models/locators/extensions/html.md) extensions.
  * Support for OPDS holds, copies and availability in `Link`, for library-specific features.
* (*alpha*) Audiobook toolkit:
  * [`AudioSession`](https://github.com/readium/r2-shared-swift/pull/91) simplifies the setup of an `AVAudioSession` and handling its interruptions.
  * [`NowPlayingInfo`](https://github.com/readium/r2-shared-swift/pull/91) helps manage the ["Now Playing"](https://developer.apple.com/documentation/mediaplayer/becoming_a_now_playable_app) information displayed on the lock screen.

#### Streamer

* `ReadiumWebPubParser` to parse all Readium Web Publication profiles, including [Audiobooks](https://readium.org/webpub-manifest/extensions/audiobook.html) and [LCP for PDF](https://readium.org/lcp-specs/notes/lcp-for-pdf.html). It parses both manifests and packages.

#### Navigator

* Support for pop-up footnotes (contributed by [@tooolbox](https://github.com/readium/r2-navigator-swift/pull/118)).
  * **This is an opt-in feature**. Reading apps can customize how footnotes are presented to the user by implementing `NavigatorDelegate.navigator(_:shouldNavigateToNoteAt:content:referrer:)`. [An example presenting footnotes in pop-ups is demonstrated in the Test App](https://github.com/readium/r2-testapp-swift/pull/328).
  * Footnotes' content is extracted with [scinfu/SwiftSoup](https://github.com/scinfu/SwiftSoup), which you may need to add to your app if you're not using Carthage or CocoaPods.
* In EPUB's user settings:
  * Support for hyphenation (contributed by [@ehapmgs](https://github.com/readium/r2-navigator-swift/pull/76)).
  * Publishers' default styles are now used by default.
  * Default line height is increased to improve readability.
* JavaScript errors are logged in Xcode's console for easier debugging.

#### LCP

* Support for [PDF](https://readium.org/lcp-specs/notes/lcp-for-pdf.html) and [Readium Audiobooks](https://readium.org/lcp-specs/notes/lcp-for-audiobooks.html) protected with LCP.

### Changed

#### Shared

* All the `Publication` shared models are now immutable, to improve code safety. This should not impact reading apps unless you created `Publication` or other models yourself.
* The `DocumentTypes` API was extended and [offers an easy way to check if your app supports a given file](https://github.com/readium/r2-testapp-swift/pull/325/files#diff-afef0c51328e306d131d64cdf716a1d1R21-R24).
* Dependencies to format-related third-party libraries such as ZIP, XML and PDF are being consolidated into `r2-shared-swift`. Therefore, `r2-shared-swift` now depends on Fuzi and ZIPFoundation. This change will improve maintainability by isolating third-party code and allow (work in progress) to substitute the default libraries with custom ones.

#### Navigator

* [Upgraded to Readium CSS 1.0.0-beta.1.](https://github.com/readium/r2-navigator-swift/pull/125)
  * Two new fonts are available: AccessibleDfa and IA Writer Duospace.
  * The file structure now follows strictly the one from [ReadiumCSS's `dist/`](https://github.com/readium/readium-css/tree/master/css/dist), for easy upgrades and custom builds replacement.
      
#### LCP

* `LCPAuthenticating` can now return hashed passphrases in addition to clear ones. [This can be used by reading apps](https://github.com/readium/r2-lcp-swift/pull/75) fetching hashed passphrases from a web service or [Authentication for OPDS](https://readium.org/lcp-specs/notes/lcp-key-retrieval.html), for example.
* Provided `LCPAuthenticating` instances are now retained by the LCP service. Therefore, you can provide one without keeping a reference around in your own code.

### Fixed

#### Streamer

* Significant performance improvement when opening PDF documents protected with LCP.
* [Prevent the embedded HTTP server from stopping when the device is locked](https://github.com/readium/r2-streamer-swift/pull/163), to allow background playback of audiobooks.

#### Navigator

* Jumping to a bookmark (`Locator`) located in a resource that is not already pre-loaded used to fail for some publications.
* Touching interactive elements in fixed-layout EPUBs, when two-page spreads are enabled.


[unreleased]: https://github.com/readium/swift-toolkit/compare/main...HEAD
[2.3.0]: https://github.com/readium/swift-toolkit/compare/2.2.0...2.3.0
[2.4.0]: https://github.com/readium/swift-toolkit/compare/2.3.0...2.4.0
[2.5.0]: https://github.com/readium/swift-toolkit/compare/2.4.0...2.5.0
[2.5.1]: https://github.com/readium/swift-toolkit/compare/2.5.0...2.5.1
[2.6.0]: https://github.com/readium/swift-toolkit/compare/2.5.1...2.6.0
[2.6.1]: https://github.com/readium/swift-toolkit/compare/2.6.0...2.6.1
[2.7.0]: https://github.com/readium/swift-toolkit/compare/2.6.1...2.7.0
[2.7.1]: https://github.com/readium/swift-toolkit/compare/2.7.0...2.7.1
[2.7.2]: https://github.com/readium/swift-toolkit/compare/2.7.1...2.7.2
[2.7.3]: https://github.com/readium/swift-toolkit/compare/2.7.2...2.7.3
[2.7.4]: https://github.com/readium/swift-toolkit/compare/2.7.3...2.7.4
[3.0.0-alpha.1]: https://github.com/readium/swift-toolkit/compare/2.7.1...3.0.0-alpha.1
[3.0.0-alpha.2]: https://github.com/readium/swift-toolkit/compare/3.0.0-alpha.1...3.0.0-alpha.2
[3.0.0-alpha.3]: https://github.com/readium/swift-toolkit/compare/3.0.0-alpha.2...3.0.0-alpha.3
[3.0.0-beta.1]: https://github.com/readium/swift-toolkit/compare/3.0.0-alpha.3...3.0.0-beta.1
[3.0.0-beta.2]: https://github.com/readium/swift-toolkit/compare/3.0.0-beta.1...3.0.0-beta.2
[3.1.0]: https://github.com/readium/swift-toolkit/compare/3.0.0...3.1.0
[3.2.0]: https://github.com/readium/swift-toolkit/compare/3.1.0...3.2.0
[3.3.0]: https://github.com/readium/swift-toolkit/compare/3.2.0...3.3.0
[3.4.0]: https://github.com/readium/swift-toolkit/compare/3.3.0...3.4.0
[3.5.0]: https://github.com/readium/swift-toolkit/compare/3.4.0...3.5.0
[3.6.0]: https://github.com/readium/swift-toolkit/compare/3.5.0...3.6.0
[3.7.0]: https://github.com/readium/swift-toolkit/compare/3.6.0...3.7.0
[3.8.0]: https://github.com/readium/swift-toolkit/compare/3.7.0...3.8.0
[3.9.0]: https://github.com/readium/swift-toolkit/compare/3.8.0...3.9.0
[3.10.0]: https://github.com/readium/swift-toolkit/compare/3.9.0...3.10.0
[3.11.0]: https://github.com/readium/swift-toolkit/compare/3.10.0...3.11.0
[4.0.0-alpha.1]: https://github.com/readium/swift-toolkit/compare/3.11.0...4.0.0-alpha.1
[4.0.0-alpha.2]: https://github.com/readium/swift-toolkit/compare/4.0.0-alpha.1...4.0.0-alpha.2
[4.0.0-alpha.3]: https://github.com/readium/swift-toolkit/compare/4.0.0-alpha.2...4.0.0-alpha.3
