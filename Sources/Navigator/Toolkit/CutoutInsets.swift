//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreGraphics
import UIKit

/// Computes the physical cutouts of a screen, such as a notch, a Dynamic
/// Island or a camera hole.
enum CutoutInsets {
    /// Returns the cutouts of the screen showing `window`, on a device of
    /// the given `idiom`.
    @MainActor static func of(_ window: UIWindow?, idiom: UIUserInterfaceIdiom) -> ContentInsetPolicy.Cutouts {
        guard let window else {
            return .zero
        }
        return cutouts(
            idiom: idiom,
            occlusions: occlusions(in: window),
            bounds: window.bounds,
            safeAreaInsets: window.safeAreaInsets
        )
    }

    /// Returns the frames of the occlusions of the screen showing `window`,
    /// or `nil` when they are unknown: before iOS 27.1, or when built with a
    /// compiler older than Swift 6.4.2 (Xcode 27.2).
    @MainActor private static func occlusions(in window: UIWindow) -> [CGRect]? {
        // The reserved regions API is only in the iOS 27.1+ SDK. Xcode 27.0
        // and 27.1 ship the same Swift 6.4.0 compiler, so the API is only
        // built with Xcode 27.2+ (Swift 6.4.2).
        #if compiler(>=6.4.2)
            if #available(iOS 27.1, *) {
                // The margins around the cutouts are only meant for
                // interactive content.
                return window.reservedRegions(kind: .occlusion)
                    .map { $0.frame.inset(by: $0.margins) }
            }
        #endif
        return nil
    }

    /// Returns the cutouts of a screen of `bounds` on a device of the given
    /// `idiom`.
    ///
    /// Only iPhones have cutouts. When the `occlusions` are unknown, the
    /// cutouts are approximated from the `safeAreaInsets` of the window, see
    /// `cutouts(clearingSafeArea:)`.
    static func cutouts(
        idiom: UIUserInterfaceIdiom,
        occlusions: [CGRect]?,
        bounds: CGRect,
        safeAreaInsets: UIEdgeInsets
    ) -> ContentInsetPolicy.Cutouts {
        guard idiom == .phone else {
            return .zero
        }
        guard let occlusions else {
            return cutouts(clearingSafeArea: safeAreaInsets)
        }
        return cutouts(among: occlusions, in: bounds)
    }

    /// Returns the cutouts of an iPhone approximated from the
    /// `safeAreaInsets` of its window, which also cover the status bar and
    /// the home indicator.
    ///
    /// Without a home indicator, the iPhone has a Home button and no cutout
    /// (e.g. iPhone SE). Its only inset is the status bar, which would move
    /// the content when the bars are toggled.
    private static func cutouts(clearingSafeArea safeAreaInsets: UIEdgeInsets) -> ContentInsetPolicy.Cutouts {
        ContentInsetPolicy.Cutouts(
            edges: safeAreaInsets.bottom > 0 ? safeAreaInsets : .zero,
            holes: .zero
        )
    }

    /// Returns the cutouts formed by the `occlusions` frames of a screen of
    /// `bounds`.
    ///
    /// The `edges` clear the bands along a whole edge, see
    /// `clearingBands(among:in:)`. The `holes` clear the top and bottom
    /// holes, see `clearingHoles(among:in:)`. The other occlusions are
    /// ignored.
    static func cutouts(among occlusions: [CGRect], in bounds: CGRect) -> ContentInsetPolicy.Cutouts {
        ContentInsetPolicy.Cutouts(
            edges: clearingBands(among: occlusions, in: bounds),
            holes: clearingHoles(among: occlusions, in: bounds)
        )
    }

    /// Returns the insets clearing the `occlusions` frames forming a band
    /// along a whole edge of `bounds`, ignoring the other ones.
    ///
    /// The bands are a notch, a Dynamic Island or the area of the status
    /// bar on devices without cutouts. The ignored occlusions include the
    /// camera hole of a folded iPhone Duo and its status bar, reported as a
    /// block in a corner.
    private static func clearingBands(among occlusions: [CGRect], in bounds: CGRect) -> UIEdgeInsets {
        occlusions.reduce(UIEdgeInsets.zero) { insets, occlusion in
            var insets = insets
            if occlusion.minX <= bounds.minX, occlusion.maxX >= bounds.maxX {
                if occlusion.minY <= bounds.minY {
                    insets.top = max(insets.top, occlusion.maxY - bounds.minY)
                } else if occlusion.maxY >= bounds.maxY {
                    insets.bottom = max(insets.bottom, bounds.maxY - occlusion.minY)
                }
            } else if occlusion.minY <= bounds.minY, occlusion.maxY >= bounds.maxY {
                if occlusion.minX <= bounds.minX {
                    insets.left = max(insets.left, occlusion.maxX - bounds.minX)
                } else if occlusion.maxX >= bounds.maxX {
                    insets.right = max(insets.right, bounds.maxX - occlusion.minX)
                }
            }
            return insets
        }
    }

    /// Returns the top and bottom insets clearing the `occlusions` frames
    /// inside the top or bottom half of `bounds` and reaching neither its
    /// left nor its right edge.
    ///
    /// The holes include the camera hole of a folded iPhone Duo. With
    /// horizontal text, a top or bottom inset only hides a few lines, while
    /// a left or right inset widens the margins of every page.
    private static func clearingHoles(among occlusions: [CGRect], in bounds: CGRect) -> UIEdgeInsets {
        occlusions.reduce(UIEdgeInsets.zero) { insets, occlusion in
            var insets = insets
            if occlusion.minX > bounds.minX, occlusion.maxX < bounds.maxX {
                if occlusion.maxY <= bounds.midY {
                    insets.top = max(insets.top, occlusion.maxY - bounds.minY)
                } else if occlusion.minY >= bounds.midY {
                    insets.bottom = max(insets.bottom, bounds.maxY - occlusion.minY)
                }
            }
            return insets
        }
    }
}
