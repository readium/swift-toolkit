//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import CoreGraphics
import Foundation
import UIKit

/// Resolves column count and line length constraints for reflowable content.
final class LayoutResolver {
    /// Result of layout resolution for reflowable content.
    struct Layout: Equatable, Sendable {
        /// Number of columns to display.
        let colCount: Int
        /// Line length in points.
        let lineLength: Double
    }

    private let baseMinMargins: Double

    init(baseMinMargins: Double = 30.0) {
        self.baseMinMargins = baseMinMargins
    }

    /// Resolves the layout using `EPUBSettings`.
    ///
    /// - Parameters:
    ///   - characterWidth: Width of one character in points, which the
    ///     optimal, minimal and maximal line lengths are multiplied by. Must
    ///     be above 0. The margins don't follow it.
    ///   - insets: Insets the margins at the ends of the lines can't be
    ///     smaller than: left and right with horizontal text, top and bottom
    ///     with vertical text.
    func layout(
        settings: EPUBSettings,
        characterWidth: Double,
        viewportSize: CGSize,
        insets: UIEdgeInsets = .zero
    ) -> Layout {
        layout(
            scroll: settings.scroll,
            verticalText: settings.verticalText,
            columnCount: settings.columnCount,
            optimalLineLength: settings.optimalLineLength,
            minimalLineLength: settings.minimalLineLength,
            maximalLineLength: settings.maximalLineLength,
            pageMargins: settings.pageMargins,
            characterWidth: characterWidth,
            viewportSize: viewportSize,
            insets: insets
        )
    }

    /// Resolves the layout using individual layout parameters.
    ///
    /// - Parameters:
    ///   - optimalLineLength: Number of characters of the optimal line
    ///     length, used with automatic columns.
    ///   - minimalLineLength: Number of characters under which the requested
    ///     columns are reduced. `0` disables the minimum.
    ///   - maximalLineLength: Number of characters the lines can't exceed.
    ///     `.infinity` disables the maximum.
    ///   - pageMargins: Factor the base minimal margins are multiplied by,
    ///     usually the `pageMargins` setting.
    ///   - characterWidth: Width of one character in points, which the line
    ///     lengths are multiplied by. Must be above 0. The margins don't
    ///     follow it.
    ///   - insets: Insets the margins at the ends of the lines can't be
    ///     smaller than: left and right with horizontal text, top and bottom
    ///     with vertical text.
    func layout(
        scroll: Bool,
        verticalText: Bool,
        columnCount: Int?,
        optimalLineLength: Double,
        minimalLineLength: Double,
        maximalLineLength: Double,
        pageMargins: Double,
        characterWidth: Double,
        viewportSize: CGSize,
        insets: UIEdgeInsets = .zero
    ) -> Layout {
        // The parameters are numbers of characters, these lengths are in
        // points. An infinite maximal line length stays infinite.
        let optimalLength = optimalLineLength * characterWidth
        let minLength = minimalLineLength * characterWidth
        let maxLength = maximalLineLength * characterWidth
        let insetsMargins = verticalText
            ? max(insets.top, insets.bottom)
            : max(insets.left, insets.right)
        let margins = max(baseMinMargins * pageMargins, insetsMargins)

        if scroll {
            return scrolledLayout(
                viewportLength: verticalText ? viewportSize.height : viewportSize.width,
                margins: margins,
                maxLength: maxLength
            )
        } else {
            return paginatedLayout(
                viewportWidth: viewportSize.width,
                requestedColCount: columnCount,
                margins: margins,
                optimalLength: optimalLength,
                maxLength: maxLength,
                minLength: minLength
            )
        }
    }

    // The lengths and margins of the functions below are in points.

    /// Returns the length left for the lines in a column of `columnLength`,
    /// with `margins` at both ends.
    ///
    /// The margins are bounded by the column, so that the length is never
    /// negative, even with margins or insets larger than a narrow viewport.
    private func availableLength(in columnLength: Double, margins: Double) -> Double {
        columnLength - min(margins, columnLength / 2) * 2
    }

    /// Returns the `available` length, limited to `maxLength`.
    ///
    /// An infinite `maxLength` (no limit) gives the `available` length.
    private func capped(_ available: Double, at maxLength: Double) -> Double {
        maxLength < available ? maxLength : available
    }

    private func scrolledLayout(
        viewportLength: Double,
        margins: Double,
        maxLength: Double
    ) -> Layout {
        let available = availableLength(in: viewportLength, margins: margins)
        let lineLength = capped(available, at: maxLength)

        return Layout(
            colCount: 1,
            lineLength: lineLength
        )
    }

    private func paginatedLayout(
        viewportWidth: Double,
        requestedColCount: Int?,
        margins: Double,
        optimalLength: Double,
        maxLength: Double,
        minLength: Double
    ) -> Layout {
        guard let requestedColCount, requestedColCount > 0 else {
            return paginatedLayoutAuto(
                margins: margins,
                optimalLength: optimalLength,
                viewportWidth: viewportWidth,
                maxLength: maxLength
            )
        }

        return paginatedLayoutNColumns(
            colCount: requestedColCount,
            margins: margins,
            viewportWidth: viewportWidth,
            minLength: minLength,
            maxLength: maxLength
        )
    }

    private func paginatedLayoutAuto(
        margins: Double,
        optimalLength: Double,
        viewportWidth: Double,
        maxLength: Double
    ) -> Layout {
        let optimalLength = min(optimalLength, viewportWidth)
        guard optimalLength > 0 else {
            return Layout(colCount: 1, lineLength: 0)
        }

        let minMarginWidthWithFloatingColCount =
            (margins * 2 * (viewportWidth / optimalLength)) / (1 + (margins * 2 / optimalLength))

        let floatingColCount = (viewportWidth - minMarginWidthWithFloatingColCount) / optimalLength
        let colCount = max(1, Int(floor(floatingColCount)))

        let available = availableLength(in: viewportWidth / Double(colCount), margins: margins)
        let lineLength = capped(available, at: maxLength)

        return Layout(colCount: colCount, lineLength: lineLength)
    }

    /// Lays out `colCount` columns, or fewer when the margins leave no room
    /// for their lines or when the lines would be shorter than `minLength`.
    ///
    /// The same `minLength` applies to every number of columns. When even a
    /// single column is shorter, it takes all the available length. A
    /// `minLength` of 0 disables the minimum.
    private func paginatedLayoutNColumns(
        colCount: Int,
        margins: Double,
        viewportWidth: Double,
        minLength: Double,
        maxLength: Double
    ) -> Layout {
        let available = availableLength(in: viewportWidth / Double(colCount), margins: margins)

        let isTooShort = available <= 0 || available < minLength
        if isTooShort, colCount > 1 {
            return paginatedLayoutNColumns(
                colCount: colCount - 1,
                margins: margins,
                viewportWidth: viewportWidth,
                minLength: minLength,
                maxLength: maxLength
            )
        }

        return Layout(
            colCount: colCount,
            lineLength: capped(available, at: maxLength)
        )
    }
}
