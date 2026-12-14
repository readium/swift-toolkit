//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import UIKit

/// Computes the insets around the publication content of a visual
/// navigator.
///
/// The insets keep the content clear of the system bars, of the cutouts of
/// the screen (such as a notch or a Dynamic Island) and of the UI of your
/// app.
///
/// Use one of the presets, extend one with `map(_:)`, or compute your own
/// insets from the `Context`. For example, to leave room for a page number
/// below the content:
///
/// ```swift
/// let policy = ContentInsetPolicy.clearingSystemBars().map { insets, _ in
///     var insets = insets
///     insets.bottom = max(insets.bottom, 44)
///     return insets
/// }
/// ```
///
/// The navigator asks for the insets when it lays out its content, for
/// example when a resource loads or the screen rotates, but not when the
/// state of your app changes. They must not depend on it, such as on the
/// visibility of your toolbars.
public struct ContentInsetPolicy: Sendable {
    private let compute: @MainActor @Sendable (Context) -> UIEdgeInsets

    /// Creates a policy computing the insets with the given closure.
    public init(_ compute: @escaping @MainActor @Sendable (Context) -> UIEdgeInsets) {
        self.compute = compute
    }

    /// Returns a policy transforming the insets computed by this policy.
    ///
    /// The `transform` closure receives the insets computed by this policy
    /// and the context.
    public func map(_ transform: @escaping @MainActor @Sendable (UIEdgeInsets, Context) -> UIEdgeInsets) -> ContentInsetPolicy {
        let compute = compute
        return ContentInsetPolicy { context in
            transform(compute(context), context)
        }
    }

    /// Information available to compute the insets of a spread.
    ///
    /// The spread being inset is not necessarily the visible one, as the
    /// navigator preloads the spreads around it. Don't use the visible state
    /// of the navigator, such as its `currentLocation`, to compute the
    /// insets.
    public struct Context {
        /// Navigator whose content is inset.
        ///
        /// Its `view` gives the trait collection and the window. For the
        /// safe area of the system bars, use
        /// `navigator.view.window?.safeAreaInsets`: the safe area of the
        /// navigator's view also includes the bars of your app.
        public let navigator: VisualNavigator

        /// Physical cutouts of the screen.
        public let cutouts: Cutouts
    }

    /// Physical cutouts of the screen, such as a notch, a Dynamic Island or
    /// a camera hole.
    ///
    /// Only iPhones have cutouts: both insets are `.zero` on other devices.
    ///
    /// The cutouts are measured from iOS 27.1, when the app is built with
    /// Xcode 27.2 or later. Before, they are approximated from the window
    /// safe area: `edges` is the window safe area on iPhones with a home
    /// indicator, and `.zero` on iPhones with a Home button. `holes` is
    /// always `.zero`.
    public struct Cutouts: Equatable, Sendable {
        /// Insets clearing the cutouts along a whole edge of the screen: a
        /// notch, a Dynamic Island, or the status bar of the iPhones without
        /// cutouts.
        public let edges: UIEdgeInsets

        /// Insets clearing the cutouts which don't span a whole edge of the
        /// screen, such as the camera hole of a folded iPhone Duo.
        public let holes: UIEdgeInsets

        static let zero = Cutouts(edges: .zero, holes: .zero)
    }

    /// Returns the insets computed by this policy in the given `context`.
    @MainActor func insets(in context: Context) -> UIEdgeInsets {
        compute(context)
    }

    /// Returns the insets computed by this policy for the given
    /// `navigator`.
    @MainActor func insets(for navigator: VisualNavigator) -> UIEdgeInsets {
        let view = navigator.view
        let cutouts = CutoutInsets.of(
            view?.window,
            idiom: view?.traitCollection.userInterfaceIdiom ?? .unspecified
        )
        return insets(in: Context(navigator: navigator, cutouts: cutouts))
    }
}

// MARK: - Presets

public extension ContentInsetPolicy {
    /// Clears only the cutouts along a whole edge of the screen on iPhone
    /// (`Cutouts.edges`), and nothing on other devices, to display the
    /// content edge to edge.
    ///
    /// On iPhone, the insets clear the notch, the Dynamic Island, or the
    /// status bar of the iPhones without cutouts. From iOS 27.1, they don't
    /// follow the status bar, so the pages don't move when it is toggled.
    /// The holes are not cleared, so the pages are not shrunk for the
    /// camera hole of a folded iPhone Duo.
    ///
    /// This is the default policy of the fixed layouts and PDF documents.
    static let clearingCutoutEdges = ContentInsetPolicy { context in
        // The cutouts are already `.zero` on other devices than iPhone.
        context.cutouts.edges
    }

    /// Clears the status bar, the home indicator and all the cutouts of the
    /// screen, with a `minimum` top and bottom inset.
    ///
    /// On iPhone, the left and right insets only clear the cutouts along a
    /// whole edge (`Cutouts.edges`), as the EPUB navigator applies them to
    /// the margins of every page with horizontal text. The top and bottom
    /// insets clear the window safe area and all the cutouts. On other
    /// devices, the insets are the window safe area.
    ///
    /// This is the default policy of the reflowable resources.
    ///
    /// - Parameter minimum: Minimal top and bottom insets for each vertical
    ///   size class of the navigator's view. When its size class is
    ///   missing, the `.regular` then the `.unspecified` values are used.
    static func clearingSystemBars(
        minimum: [UIUserInterfaceSizeClass: (top: CGFloat, bottom: CGFloat)] = [
            .compact: (34, 34),
            .regular: (62, 62),
        ]
    ) -> ContentInsetPolicy {
        ContentInsetPolicy { context in
            let view = context.navigator.view
            return insetsClearingSystemBars(
                idiom: view?.traitCollection.userInterfaceIdiom ?? .unspecified,
                verticalSizeClass: view?.traitCollection.verticalSizeClass ?? .unspecified,
                windowSafeAreaInsets: view?.window?.safeAreaInsets ?? .zero,
                cutouts: context.cutouts,
                minimum: minimum
            )
        }
    }

    /// Returns the insets of `clearingSystemBars(minimum:)` on a device of
    /// the given `idiom`.
    internal static func insetsClearingSystemBars(
        idiom: UIUserInterfaceIdiom,
        verticalSizeClass: UIUserInterfaceSizeClass,
        windowSafeAreaInsets: UIEdgeInsets,
        cutouts: Cutouts,
        minimum: [UIUserInterfaceSizeClass: (top: CGFloat, bottom: CGFloat)]
    ) -> UIEdgeInsets {
        var insets = windowSafeAreaInsets

        // On iPhone, the left and right insets of the safe area are
        // replaced with the cutout edges, as iPhone Duo reports its status
        // bar, in the top right corner, as a whole side.
        if idiom == .phone {
            insets.left = cutouts.edges.left
            insets.right = cutouts.edges.right
            insets.top = max(insets.top, cutouts.edges.top, cutouts.holes.top)
            insets.bottom = max(insets.bottom, cutouts.edges.bottom, cutouts.holes.bottom)
        }

        let minimum = minimum[verticalSizeClass]
            ?? minimum[.regular]
            ?? minimum[.unspecified]
            ?? (top: 0, bottom: 0)
        insets.top = max(insets.top, minimum.top)
        insets.bottom = max(insets.bottom, minimum.bottom)

        return insets
    }
}
