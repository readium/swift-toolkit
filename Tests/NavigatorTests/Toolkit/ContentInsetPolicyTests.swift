//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

@testable import ReadiumNavigator
import ReadiumShared
import Testing
import UIKit

struct ContentInsetPolicyTests {
    typealias Cutouts = ContentInsetPolicy.Cutouts

    struct SystemBars: Sendable, CustomTestStringConvertible {
        let name: String
        var idiom: UIUserInterfaceIdiom = .phone
        var verticalSizeClass: UIUserInterfaceSizeClass = .regular
        let windowSafeAreaInsets: UIEdgeInsets
        var cutouts: Cutouts = .zero
        let expected: UIEdgeInsets

        var testDescription: String {
            name
        }
    }

    /// On iPhone, the left and right insets are the cutout edges, and the top
    /// and bottom insets clear the safe area and all the cutouts. Other
    /// devices clear the safe area. The top and bottom insets are at least
    /// the default minimum of the vertical size class.
    @Test("insets clearing the system bars", arguments: [
        SystemBars(
            name: "iPhone portrait, the safe area at the top and the minimum at the bottom",
            windowSafeAreaInsets: UIEdgeInsets(top: 70, left: 0, bottom: 34, right: 0),
            cutouts: Cutouts(edges: UIEdgeInsets(top: 54, left: 0, bottom: 0, right: 0), holes: .zero),
            expected: UIEdgeInsets(top: 70, left: 0, bottom: 62, right: 0)
        ),
        SystemBars(
            name: "iPhone landscape, the cutout edges replacing the left and right safe area",
            verticalSizeClass: .compact,
            windowSafeAreaInsets: UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62),
            cutouts: Cutouts(edges: UIEdgeInsets(top: 0, left: 54, bottom: 0, right: 0), holes: .zero),
            expected: UIEdgeInsets(top: 34, left: 54, bottom: 34, right: 0)
        ),
        SystemBars(
            name: "iPhone, the cutout edges deeper than the safe area",
            verticalSizeClass: .compact,
            windowSafeAreaInsets: UIEdgeInsets(top: 20, left: 0, bottom: 21, right: 0),
            cutouts: Cutouts(edges: UIEdgeInsets(top: 40, left: 0, bottom: 50, right: 0), holes: .zero),
            expected: UIEdgeInsets(top: 40, left: 0, bottom: 50, right: 0)
        ),
        SystemBars(
            name: "iPhone Duo folded, the holes deeper than the safe area and the status bar side ignored",
            windowSafeAreaInsets: UIEdgeInsets(top: 0, left: 0, bottom: 20, right: 84),
            cutouts: Cutouts(edges: .zero, holes: UIEdgeInsets(top: 66.33, left: 0, bottom: 70, right: 0)),
            expected: UIEdgeInsets(top: 66.33, left: 0, bottom: 70, right: 0)
        ),
        SystemBars(
            name: "iPad, the safe area and the minimum, ignoring the cutouts",
            idiom: .pad,
            windowSafeAreaInsets: UIEdgeInsets(top: 80, left: 10, bottom: 20, right: 15),
            cutouts: testCutouts,
            expected: UIEdgeInsets(top: 80, left: 10, bottom: 62, right: 15)
        ),
    ])
    func clearingSystemBars(_ test: SystemBars) {
        #expect(
            ContentInsetPolicy.insetsClearingSystemBars(
                idiom: test.idiom,
                verticalSizeClass: test.verticalSizeClass,
                windowSafeAreaInsets: test.windowSafeAreaInsets,
                cutouts: test.cutouts,
                minimum: [.compact: (34, 34), .regular: (62, 62)]
            ) == test.expected
        )
    }

    struct Minimum: Sendable, CustomTestStringConvertible {
        let name: String
        let minimum: [UIUserInterfaceSizeClass: (top: CGFloat, bottom: CGFloat)]
        let verticalSizeClass: UIUserInterfaceSizeClass
        let expected: (top: CGFloat, bottom: CGFloat)

        var testDescription: String {
            name
        }
    }

    /// The minimum of the vertical size class falls back on the `.regular`,
    /// then the `.unspecified` one, then zero.
    @Test("minimum top and bottom insets of the vertical size class", arguments: [
        Minimum(name: "of the size class", minimum: [.compact: (10, 20), .regular: (30, 40), .unspecified: (50, 60)], verticalSizeClass: .compact, expected: (10, 20)),
        Minimum(name: "falling back on the regular size class", minimum: [.regular: (30, 40), .unspecified: (50, 60)], verticalSizeClass: .compact, expected: (30, 40)),
        Minimum(name: "falling back on the unspecified size class", minimum: [.unspecified: (50, 60)], verticalSizeClass: .compact, expected: (50, 60)),
        Minimum(name: "falling back on zero", minimum: [:], verticalSizeClass: .compact, expected: (0, 0)),
    ])
    func clearingSystemBarsMinimum(_ test: Minimum) {
        let insets = ContentInsetPolicy.insetsClearingSystemBars(
            idiom: .pad,
            verticalSizeClass: test.verticalSizeClass,
            windowSafeAreaInsets: .zero,
            cutouts: .zero,
            minimum: test.minimum
        )
        #expect(insets == UIEdgeInsets(top: test.expected.top, left: 0, bottom: test.expected.bottom, right: 0))
    }

    /// The transform receives the insets of the extended policy and the
    /// context, and returns the insets of the new policy.
    @Test("map transforms the insets of the base policy") @MainActor func map() throws {
        let navigator = try PDFNavigatorViewController(
            publication: Publication(manifest: Manifest(
                metadata: Metadata(title: "Test"),
                readingOrder: [Link(href: "doc.pdf", mediaType: .pdf)]
            )),
            initialLocation: nil
        )
        let context = ContentInsetPolicy.Context(navigator: navigator, cutouts: testCutouts)

        let policy = ContentInsetPolicy { $0.cutouts.edges }
            .map { insets, context in
                var insets = insets
                insets.top = context.cutouts.holes.top
                insets.bottom += 44
                return insets
            }

        #expect(policy.insets(in: context) == UIEdgeInsets(top: 70, left: 20, bottom: 54, right: 30))
    }
}

/// Cutouts with a top hole deeper than the top edge, as with a teardrop
/// notch.
private let testCutouts = ContentInsetPolicy.Cutouts(
    edges: UIEdgeInsets(top: 54, left: 20, bottom: 10, right: 30),
    holes: UIEdgeInsets(top: 70, left: 0, bottom: 15, right: 0)
)
