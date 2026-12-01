//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreGraphics
import UIKit

/// Insets clearing the physical cutouts of a screen, such as a notch, a
/// Dynamic Island or a camera hole.
enum CutoutInsets {
    /// Returns the insets clearing the cutouts of the screen showing
    /// `window`, or `nil` when they are unknown: before iOS 27.1, or when
    /// built with a compiler older than Swift 6.4.2 (Xcode 27.2).
    @MainActor static func of(_ window: UIWindow) -> UIEdgeInsets? {
        // The reserved regions API is only in the iOS 27.1+ SDK. Xcode 27.0
        // and 27.1 ship the same Swift 6.4.0 compiler, so the API is only
        // built with Xcode 27.2+ (Swift 6.4.2).
        #if compiler(>=6.4.2)
            if #available(iOS 27.1, *) {
                // The margins around the cutouts are only meant for
                // interactive content.
                let occlusions = window.reservedRegions(kind: .occlusion)
                    .map { $0.frame.inset(by: $0.margins) }
                return insets(among: occlusions, in: window.bounds)
            }
        #endif
        return nil
    }

    /// Returns the insets clearing the `occlusions` frames of a screen of
    /// `bounds`.
    ///
    /// The left and right insets only clear the bands along a whole edge,
    /// see `clearingBands(among:in:)`. The top and bottom insets also clear
    /// the holes, see `clearingHoles(among:in:)`.
    static func insets(among occlusions: [CGRect], in bounds: CGRect) -> UIEdgeInsets {
        let bands = clearingBands(among: occlusions, in: bounds)
        let holes = clearingHoles(among: occlusions, in: bounds)
        return UIEdgeInsets(
            top: max(bands.top, holes.top),
            left: bands.left,
            bottom: max(bands.bottom, holes.bottom),
            right: bands.right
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
