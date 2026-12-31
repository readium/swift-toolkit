# Navigator

You can use a Readium Navigator to present the publication to the user. The `Navigator` renders resources on the screen and offers APIs and user interactions for navigating the contents.

> [!IMPORTANT]
> Navigators do not have user interfaces besides the view that displays the publication. Applications are responsible for providing a user interface with bookmark buttons, a progress bar, etc.

## Default implementations

The Readium toolkit comes with several `Navigator` implementations for different publication profiles. Some are `UIViewController`s, designed to be added to your view hierarchy, while others are chromeless and can be used in the background.

| Navigator                     | Profile     | Formats                                                               |
|-------------------------------|-------------|-----------------------------------------------------------------------|
| `EPUBNavigatorViewController` | `epub`      | EPUB (`.epub`), Readium Web Publication (`.webpub`)                   |
| `PDFNavigatorViewController`  | `pdf`       | PDF (`.pdf`), LCP-protected PDF (`.lcpdf`)                            |
| `CBZNavigatorViewController`  | `divina`    | Zipped Comic Book (`cbz`), Readium Divina (`.divina`)                 |
| `AudioNavigator`              | `audiobook` | Zipped Audio Book (`.zab`), Readium Audiobook (`.audiobook`, `.lcpa`) |

To find out which Navigator is compatible with a publication, refer to its [profile](https://readium.org/webpub-manifest/profiles/). Use `publication.conforms(to:)` to identify the publication's profile.

```swift
if publication.conforms(to: .epub) {
    let navigator = try EPUBNavigatorViewController(
        publication: publication,
        initialLocation: lastReadLocation
    )

    hostViewController.present(navigator, animated: true)
}
```

## Navigator APIs

Navigators implement a set of shared interfaces to help reuse the reading logic across publication profiles. For example, instead of using specific implementations like `EPUBNavigatorViewController`, use the `Navigator` interface to create a location history manager compatible with all Navigator types.

You can create custom Navigators and easily integrate them into your app with minimal modifications by implementing these interfaces.

### `Navigator` interface

All Navigators implement the `Navigator` interface, which provides the foundation for navigating resources in a `Publication`. You can use it to move through the publication's content or to find the current position.

Note that this interface does not specify how the content is presented to the user.

### `VisualNavigator` interface

Navigators rendering the content visually on the screen implement the `VisualNavigator` interface. This interface offers details about the presentation style (e.g., scrolled, right-to-left, etc.) and allows monitoring input events like taps or keyboard strokes.

### `SelectableNavigator` interface

Navigators enabling users to select parts of the content implement `SelectableNavigator`. You can use it to extract the `Locator` and content of the selected portion.

### `DecorableNavigator` interface

A Decorable Navigator is able to render decorations over a publication, such as highlights or margin icons.

To implement user highlights in your app, see the [Highlights guide](Highlights.md). For a deeper look at the API or to build a custom decoration style, see the [Decorations guide](Decorations.md).

## Instantiating a Navigator

### Visual Navigators

The Visual Navigators are implemented as `UIViewController` and must be added to your iOS view hierarchy to render the publication contents. 

```swift
let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: lastReadLocation
)

hostViewController.present(navigator, animated: true)
```

### Audio Navigator

The `AudioNavigator` is chromeless and does not provide any user interface, allowing you to create your own custom UI.

```swift
let navigator = AudioNavigator(
    publication: publication,
    initialLocation: lastReadLocation
)

navigator.play()
```

See the [Audiobook guide](Audiobook.md) to learn how to observe and control the playback.

## Navigating the contents of the publication

The `Navigator` interface offers various `go` APIs for navigating the publication. For instance:

* to the previous or next pages: `navigator.goForward()` or `navigator.goBackward()`
* to a link from the `publication.tableOfContents` or `publication.readingOrder`: `navigator.go(to: link)`
* to a locator from a search result: `navigator.go(to: locator)`

## Reading progression

### Saving and restoring the last read location

Navigators don't store any data permanently. Therefore, it is your responsibility to save the last read location in your database and restore it when creating a new Navigator.

You can observe the current position in the publication by implementing a `NavigatorDelegate`.

```swift
navigator.delegate = MyNavigatorDelegate()

@MainActor class MyNavigatorDelegate: NavigatorDelegate {

    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        if let position = locator.locations.position {
            print("At position \(position)")
        }
        if let progression = locator.locations.progression {
            print("Progression in the current resource: \(progression.formatted(.percent))")
        }
        if let totalProgression = locator.locations.totalProgression {
            print("Total progression in the publication: \(totalProgression.formatted(.percent))")
        }

        // Save the position in your bookshelf database
        database.saveLastReadLocation(locator.jsonString)
    }
}
```

The `Locator` object may be serialized to JSON in your database, and deserialized to set the initial location when creating the navigator.

```swift
let lastReadLocation = try? Locator(jsonString: database.lastReadLocation())

let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: lastReadLocation
)
```

### Bookmarking the current location

Use a Navigator's `currentLocation` property to persists the current position, for instance as a bookmark.

After the user selects a bookmark from your user interface, navigate to it using `navigator.go(bookmark.locator)`.

### Displaying a progression slider

To display a percentage-based progression slider, use the `locations.totalProgression` property of the `currentLocation`. This property holds the total progression across an entire publication.

Given a progression from 0 to 1, you can obtain a `Locator` object from the `Publication`. This can be used to navigate to a specific percentage within the publication.

```swift
if let locator = await publication.locate(progression: 0.5) {
    await navigator.go(to: locator)
}
```

### Displaying the number of positions

> [!NOTE]
> Readium does not have the concept of pages, as they are not useful when dealing with reflowable publications across different screen sizes. Instead, we use [**positions**](https://readium.org/architecture/models/locators/positions/) which remain stable even when the user changes the font size or device.

Not all Navigators provide positions, but most `VisualNavigator` implementations do. To find the total positions in the publication, use `try await publication.positions().get().count`. You can get the current position with `navigator.currentLocation?.locations.position`.

## Navigating with edge taps and keyboard arrows

Readium provides a `DirectionalNavigationAdapter` helper to turn pages when the user taps the edge of the screen or presses the arrow or space keys.

Bind it to your `Navigator` instance before adding your own input observers, so it takes precedence.

```swift
// Store the adapter in a property, as the navigator doesn't retain it.
directionalNavigationAdapter = DirectionalNavigationAdapter()
directionalNavigationAdapter.bind(to: navigator)

// Toggle the navigation bar when the user taps outside the edge zones.
token = navigator.addObserver(.tap { [weak self] _ in
    self?.toggleNavigationBar()
    return true
})
```

`DirectionalNavigationAdapter` offers many customization options. Take a look at its API.

## Content insets

The Visual Navigators inset the publication content to keep it clear of the system bars, of the cutouts of the screen (such as a notch or a Dynamic Island) and of your app's UI. A `ContentInsetPolicy` given in the navigator configuration computes these insets:

* The EPUB Navigator uses `reflowableContentInsetPolicy` for the reflowable resources, and `fixedContentInsetPolicy` for the fixed-layout ones.
* The PDF Navigator uses `contentInsetPolicy`.

Two presets are used by default:

* `.clearingSystemBars(minimum:)` for the reflowable resources clears the status bar, the home indicator and all the cutouts, with a minimal top and bottom inset depending on the vertical size class. On iPhone, its left and right insets only clear the cutouts along a whole edge.
* `.clearingCutoutEdges` for the fixed layouts and PDF documents only clears the cutouts along a whole edge on iPhone, such as the notch or the Dynamic Island. Other devices display the pages edge to edge.

To leave additional room for your UI, extend a preset with `map(_:)`, which receives the insets it computed. For example, to display a page number below the text of the reflowable resources:

```swift
let navigator = try EPUBNavigatorViewController(
    publication: publication,
    initialLocation: lastReadLocation,
    config: .init(
        reflowableContentInsetPolicy: .clearingSystemBars().map { insets, _ in
            var insets = insets
            insets.bottom += 24
            return insets
        }
    )
)
```

You can also write your own policy with `ContentInsetPolicy { context in ... }`.

## User preferences

Readium Navigators support user preferences, such as font size or background color. Take a look at [the Preferences API guide](Preferences.md) for more information.
