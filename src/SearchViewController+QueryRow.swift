/*
 * Copyright (c) 2026 Jose Pereira <onaips@gmail.com>.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, version 3.
 *
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
 * General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import Cocoa

extension SearchViewController {
    // MARK: - Query Row

    /// Query-row magnifier glyph: leading edge, side and gap to the field text.
    static let queryGlyphLeading: CGFloat = 12
    static let queryGlyphSide: CGFloat = 18
    static let queryGlyphGap: CGFloat = 8

    /// Installs Spotlight's query-row decoration: a magnifier glyph left of the field and a
    /// hairline separator between the field row and the results. Plain views positioned by
    /// layoutContent and recolored by updateColors.
    func installQueryRowDecoration() {
        let glyph = NSImageView(frame: .zero)
        glyph.image = NSImage(systemSymbolName: "magnifyingglass",
                              accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 15, weight: .regular))
        // Dynamic, so it resolves per theme at draw time; updateColors re-tints on changes.
        glyph.contentTintColor = NSColor.secondaryLabelColor
        view.addSubview(glyph)
        searchGlyphView = glyph
        let separator = NSView(frame: .zero)
        separator.wantsLayer = true
        view.addSubview(separator)
        querySeparatorView = separator
    }

    /// Positions field and results for the current layout: horizontal keeps the storyboard
    /// geometry (field left, results beside it), vertical stacks the field above the list.
    func layoutContent(vertical: Bool) {
        let width = view.bounds.width
        let height = view.bounds.height
        let rowHeight = ResultsView.rowHeight
        let fieldX = Self.queryGlyphLeading + Self.queryGlyphSide + Self.queryGlyphGap
        if vertical {
            let fieldHeight = Self.fieldRowHeight
            searchGlyphView?.frame = NSRect(x: Self.queryGlyphLeading,
                                            y: height - fieldHeight
                                                + (fieldHeight - Self.queryGlyphSide) / 2,
                                            width: Self.queryGlyphSide, height: Self.queryGlyphSide)
            // The hairline spans the panel edge to edge, at the field row's bottom edge.
            querySeparatorView?.frame = NSRect(x: 0, y: height - fieldHeight - 1, width: width, height: 1)
            searchText.frame = NSRect(x: fieldX, y: height - fieldHeight,
                                      width: width - fieldX - 10, height: fieldHeight)
            // The clip stops short of the window bottom by the padding, so the last card keeps
            // air from the panel edge whether scrolled to the end or not, and short of the
            // field row by queryListGap, so the first card keeps Spotlight-like air below the
            // hairline.
            resultsText.enclosingScrollView?.frame = NSRect(x: 10, y: ResultsView.verticalListBottomPadding,
                                                            width: width - 20,
                                                            height: height - fieldHeight
                                                                - Self.queryListGap
                                                                - ResultsView.verticalListBottomPadding)
        } else {
            searchGlyphView?.frame = NSRect(x: Self.queryGlyphLeading,
                                            y: (rowHeight - Self.queryGlyphSide) / 2,
                                            width: Self.queryGlyphSide, height: Self.queryGlyphSide)
            // The bar's analogue of the separator: a vertical hairline in the gap between
            // field and results. The gap (160..174) is wide enough to keep both clear.
            querySeparatorView?.frame = NSRect(x: 167, y: 0, width: 1, height: rowHeight)
            searchText.frame = NSRect(x: fieldX, y: 0, width: 160 - fieldX, height: rowHeight)
            resultsText.enclosingScrollView?.frame = NSRect(x: 174, y: 0, width: width - 174, height: rowHeight)
        }
    }
}
