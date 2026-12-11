//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

@testable import ReadiumNavigator
import Testing
import UIKit

struct CutoutInsetsTests {
    typealias Cutouts = ContentInsetPolicy.Cutouts

    struct Occlusions: Sendable, CustomTestStringConvertible {
        let name: String
        var bounds: CGRect = defaultBounds
        let occlusions: [CGRect]
        var edges: UIEdgeInsets = .zero
        var holes: UIEdgeInsets = .zero

        var testDescription: String {
            name
        }
    }

    /// The bands along a whole edge are the `edges`, insetting this edge by
    /// their depth. The holes, inside the top or bottom half and reaching
    /// neither the left nor the right edge, are the `holes`, insetting the
    /// edge of their half. The deepest occlusion of an edge wins.
    @Test("cutouts formed by the occlusions", arguments: [
        Occlusions(name: "none", occlusions: []),
        Occlusions(name: "a top band overflowing the bounds", occlusions: [CGRect(x: 0, y: 10, width: 420, height: 64)], edges: UIEdgeInsets(top: 54, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "a right band overflowing the bounds", occlusions: [CGRect(x: 370, y: 0, width: 60, height: 840)], edges: UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 40)),
        Occlusions(
            name: "the deepest of two bands on each edge",
            occlusions: [
                CGRect(x: 10, y: 20, width: 400, height: 62), CGRect(x: 10, y: 20, width: 400, height: 54),
                CGRect(x: 10, y: 780, width: 400, height: 40), CGRect(x: 10, y: 790, width: 400, height: 30),
                CGRect(x: 10, y: 20, width: 60, height: 800), CGRect(x: 10, y: 20, width: 54, height: 800),
                CGRect(x: 360, y: 20, width: 50, height: 800), CGRect(x: 390, y: 20, width: 20, height: 800),
            ],
            edges: UIEdgeInsets(top: 62, left: 60, bottom: 40, right: 50)
        ),
        Occlusions(
            name: "the deepest of two holes in each half",
            occlusions: [
                CGRect(x: 50, y: 60, width: 40, height: 40), CGRect(x: 300, y: 30, width: 40, height: 40),
                CGRect(x: 50, y: 700, width: 40, height: 40), CGRect(x: 300, y: 730, width: 40, height: 40),
            ],
            holes: UIEdgeInsets(top: 80, left: 0, bottom: 120, right: 0)
        ),
        Occlusions(name: "a teardrop notch touching the top edge, as a hole", occlusions: [CGRect(x: 150, y: 20, width: 120, height: 37)], holes: UIEdgeInsets(top: 37, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "a hole ending at the middle", occlusions: [CGRect(x: 200, y: 380, width: 30, height: 40)], holes: UIEdgeInsets(top: 400, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "a hole starting at the middle", occlusions: [CGRect(x: 200, y: 420, width: 30, height: 40)], holes: UIEdgeInsets(top: 0, left: 0, bottom: 400, right: 0)),
        Occlusions(
            name: "a hole deeper than the top band",
            occlusions: [CGRect(x: 10, y: 20, width: 400, height: 54), CGRect(x: 200, y: 20, width: 30, height: 70)],
            edges: UIEdgeInsets(top: 54, left: 0, bottom: 0, right: 0),
            holes: UIEdgeInsets(top: 70, left: 0, bottom: 0, right: 0)
        ),
        // Neither bands nor holes.
        Occlusions(name: "in the top right corner", occlusions: [CGRect(x: 330, y: 20, width: 80, height: 90)]),
        Occlusions(name: "in the bottom left corner", occlusions: [CGRect(x: 10, y: 730, width: 40, height: 90)]),
        Occlusions(name: "across the width, away from the top and bottom edges", occlusions: [CGRect(x: 10, y: 400, width: 400, height: 30)]),
        Occlusions(name: "across the height, away from the left and right edges", occlusions: [CGRect(x: 200, y: 20, width: 30, height: 800)]),
        Occlusions(name: "crossing the middle", occlusions: [CGRect(x: 200, y: 400, width: 30, height: 30)]),
    ])
    func cutouts(_ test: Occlusions) {
        #expect(CutoutInsets.cutouts(among: test.occlusions, in: test.bounds) == Cutouts(edges: test.edges, holes: test.holes))
    }

    /// The occlusions reported by actual devices, without their margins. On
    /// iPhone Duo, the status bar in the top right corner (82pt high, or
    /// 174pt with the bars visible) is neither an edge nor a hole.
    @Test("cutouts of actual devices", arguments: [
        Occlusions(name: "iPhone 17 portrait", bounds: CGRect(x: 0, y: 0, width: 402, height: 874), occlusions: [CGRect(x: 0, y: 0, width: 402, height: 54)], edges: UIEdgeInsets(top: 54, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "iPhone 17 landscape", bounds: CGRect(x: 0, y: 0, width: 874, height: 402), occlusions: [CGRect(x: 0, y: 0, width: 54, height: 402)], edges: UIEdgeInsets(top: 0, left: 54, bottom: 0, right: 0)),
        Occlusions(name: "iPhone SE landscape, top of the device on the right", bounds: CGRect(x: 0, y: 0, width: 667, height: 375), occlusions: [CGRect(x: 647, y: 0, width: 20, height: 375)], edges: UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 20)),
        Occlusions(name: "iPhone Duo folded portrait, with the bars hidden", bounds: CGRect(x: 0, y: 0, width: 466, height: 678), occlusions: [CGRect(x: 399.67, y: 29.33, width: 37, height: 37), CGRect(x: 382, y: 0, width: 84, height: 82)], holes: UIEdgeInsets(top: 66.33, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "iPhone Duo folded portrait, with the bars visible", bounds: CGRect(x: 0, y: 0, width: 466, height: 678), occlusions: [CGRect(x: 399.67, y: 29.33, width: 37, height: 37), CGRect(x: 382, y: 0, width: 84, height: 174)], holes: UIEdgeInsets(top: 66.33, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "iPhone Duo folded landscape", bounds: CGRect(x: 0, y: 0, width: 678, height: 466), occlusions: [CGRect(x: 29, y: 29, width: 37, height: 37)], holes: UIEdgeInsets(top: 66, left: 0, bottom: 0, right: 0)),
        Occlusions(name: "iPhone Duo unfolded portrait", bounds: CGRect(x: 0, y: 0, width: 669, height: 951), occlusions: [CGRect(x: 525, y: 0, width: 144, height: 82)]),
        Occlusions(name: "iPhone Duo unfolded landscape", bounds: CGRect(x: 0, y: 0, width: 951, height: 669), occlusions: [CGRect(x: 867, y: 0, width: 84, height: 124)]),
    ])
    func deviceOcclusions(_ test: Occlusions) {
        #expect(CutoutInsets.cutouts(among: test.occlusions, in: test.bounds) == Cutouts(edges: test.edges, holes: test.holes))
    }

    struct Device: Sendable, CustomTestStringConvertible {
        let name: String
        let idiom: UIUserInterfaceIdiom
        var occlusions: [CGRect]?
        let safeAreaInsets: UIEdgeInsets
        let expected: Cutouts

        var testDescription: String {
            name
        }
    }

    /// Only iPhones have cutouts. Before iOS 27.1, when the occlusions are
    /// unknown, the edges are the safe area insets, except on iPhones with a
    /// Home button, whose only inset is the status bar.
    @Test("cutouts of a device", arguments: [
        Device(name: "iPhone SE portrait, before iOS 27.1", idiom: .phone, safeAreaInsets: UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0), expected: .zero),
        Device(name: "iPhone 17 portrait, before iOS 27.1", idiom: .phone, safeAreaInsets: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), expected: Cutouts(edges: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), holes: .zero)),
        Device(name: "iPhone 17 landscape, before iOS 27.1", idiom: .phone, safeAreaInsets: UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62), expected: Cutouts(edges: UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62), holes: .zero)),
        Device(name: "iPhone 17 portrait, from the occlusions rather than the safe area", idiom: .phone, occlusions: [CGRect(x: 0, y: 0, width: 402, height: 54)], safeAreaInsets: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), expected: Cutouts(edges: UIEdgeInsets(top: 54, left: 0, bottom: 0, right: 0), holes: .zero)),
        Device(name: "iPad, before iOS 27.1", idiom: .pad, safeAreaInsets: UIEdgeInsets(top: 24, left: 0, bottom: 20, right: 0), expected: .zero),
        Device(name: "iPad, with occlusions", idiom: .pad, occlusions: [CGRect(x: 0, y: 0, width: 402, height: 24)], safeAreaInsets: UIEdgeInsets(top: 24, left: 0, bottom: 20, right: 0), expected: .zero),
    ])
    func devices(_ test: Device) {
        #expect(
            CutoutInsets.cutouts(
                idiom: test.idiom,
                occlusions: test.occlusions,
                bounds: CGRect(x: 0, y: 0, width: 402, height: 874),
                safeAreaInsets: test.safeAreaInsets
            ) == test.expected
        )
    }
}

private let defaultBounds = CGRect(x: 10, y: 20, width: 400, height: 800)
