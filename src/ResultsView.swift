/*
 * Copyright (c) 2016 Jose Pereira <onaips@gmail.com>.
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

/// Draws results as a single horizontal row (dmenu-style) or one row per result
/// (Spotlight-style), following the Appearance list layout setting. Text is measured once
/// per list/font change (`layoutItems`), so `draw` only paints the items intersecting
/// the dirty rect.
class ResultsView: NSView {
    let rectFillPadding: CGFloat = 5
    let itemSpacing: CGFloat = 10
    let iconSpacing: CGFloat = 4
    /// Height of one result row in vertical mode; the horizontal bar is the same height.
    static let rowHeight: CGFloat = 36
    /// Corner radius of the rounded selection highlight.
    static let highlightCornerRadius: CGFloat = 6
    /// Insets of the vertical-mode highlight inside its row: a card, not a full-width band.
    static let highlightHorizontalInset: CGFloat = 4
    static let highlightVerticalInset: CGFloat = 3
    /// Clip inset under the vertical list: the scroll view stops this far short of the panel
    /// bottom, so the last card keeps air there scrolled or not.
    static let verticalListBottomPadding: CGFloat = 8
    private let appearanceManager = AppearanceManager.shared
    private(set) var resultsList: [ListItem] = []

    private var isVerticalLayout: Bool { appearanceManager.listLayout == .vertical }

    /// Vertical rows stack top-down, so the view flips; horizontal keeps default coordinates.
    override var isFlipped: Bool { isVerticalLayout }

    /// Items actually drawn: the list, or a placeholder when empty.
    private var drawList: [ListItem] = []
    /// Measured text size and x offset for each entry of `drawList`.
    private var itemSizes: [NSSize] = []
    private var itemOffsets: [CGFloat] = []
    /// File whose icon precedes each item's text, when icons are on. Icons themselves are
    /// fetched lazily in `draw`, so only visible items ever hit `NSWorkspace`.
    private var itemIconURLs: [URL?] = []
    /// Square icon side, matching the text height; 0 when icons are off.
    private(set) var iconSide: CGFloat = 0

    var selectedRect: NSRect {
        return highlightRect(at: selectedIndexValue)
    }

    var selectedIndexValue: Int = 0
    var selectedIndex: Int {
        get {
            return selectedIndexValue
        }
        set {
            if newValue < 0 || newValue >= resultsList.count || newValue == selectedIndexValue {
                return
            }

            let previous = selectedIndexValue
            selectedIndexValue = newValue
            setNeedsDisplay(highlightRect(at: previous))
            setNeedsDisplay(highlightRect(at: newValue))
            scrollToVisible(revealRect(at: newValue))
        }
    }

    /// Rect the clip scrolls to make a row visible: the row band around the highlight. The
    /// band is the highlight grown by the highlight insets, so minimal reveal leaves the card
    /// one inset inside the clip edge, and the document-edge clamps park the first and last
    /// rows at the resting offsets — wrapping no longer shifts the container against the panel.
    func revealRect(at index: Int) -> NSRect {
        return highlightRect(at: index).insetBy(dx: -Self.highlightHorizontalInset,
                                                dy: -Self.highlightVerticalInset)
    }

    var list: [ListItem] {
        get {
            return resultsList
        }
        set {
            selectedIndexValue = 0
            resultsList = newValue
            layoutItems()
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        layoutItems()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        layoutItems()
    }

    func selectedItem() -> ListItem? {
        if selectedIndexValue < 0 || selectedIndexValue >= resultsList.count {
            return nil
        } else {
            return resultsList[selectedIndexValue]
        }
    }

    func clear() {
        list = []
    }

    /// Re-measures every item; call when the font or the icon setting changes.
    func invalidateLayout() {
        layoutItems()
    }

    private func layoutItems() {
        drawList = resultsList.isEmpty ? [ListItem(name: "No results", data: nil)] : resultsList
        let font = appearanceManager.currentFont
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let showIcons = appearanceManager.showIcons
        iconSide = showIcons ? ceil(font.ascender - font.descender) : 0

        itemSizes.removeAll(keepingCapacity: true)
        itemOffsets.removeAll(keepingCapacity: true)
        itemIconURLs.removeAll(keepingCapacity: true)
        itemSizes.reserveCapacity(drawList.count)
        itemOffsets.reserveCapacity(drawList.count)
        itemIconURLs.reserveCapacity(drawList.count)

        var textX = rectFillPadding
        for item in drawList {
            var size = (item.name as NSString).size(withAttributes: attributes)
            let iconURL = showIcons ? item.fileURL : nil
            if iconURL != nil {
                size.width += iconSide + iconSpacing
                size.height = max(size.height, iconSide)
            }
            itemSizes.append(size)
            itemOffsets.append(textX)
            itemIconURLs.append(iconURL)
            textX += itemSpacing + size.width
        }

        if isVerticalLayout {
            // One row per item; the document spans the clip's width and grows with the rows.
            // The bottom air lives in the clip inset (see layoutContent), not in the document.
            let width = enclosingScrollView?.contentView.bounds.width ?? frame.width
            setFrameSize(NSSize(width: width, height: CGFloat(drawList.count) * Self.rowHeight))
        } else {
            // Trailing padding mirrors the leading one instead of leaving a full item gap.
            // The height comes from the clip, not the inherited frame: a vertical session
            // would otherwise leave a stale multi-row height behind after switching back.
            let height = enclosingScrollView?.contentView.bounds.height ?? frame.height
            setFrameSize(NSSize(width: textX - itemSpacing + rectFillPadding, height: height))
        }
        needsDisplay = true
        scrollToVisible(revealRect(at: selectedIndexValue))
    }

    /// Icon (if any) plus text of one item.
    private func contentRect(at index: Int) -> NSRect {
        let size = itemSizes[index]
        if isVerticalLayout {
            let originY = CGFloat(index) * Self.rowHeight + (Self.rowHeight - size.height) / 2
            return NSRect(x: rectFillPadding, y: originY, width: size.width, height: size.height)
        }
        return NSRect(x: itemOffsets[index], y: (bounds.height - size.height) / 2,
                      width: size.width, height: size.height)
    }

    private func highlightRect(at index: Int) -> NSRect {
        guard index >= 0, index < itemSizes.count else {
            return NSRect()
        }
        if isVerticalLayout {
            // A rounded card inset inside the row, Spotlight-style; rows keep their fixed
            // height, so the culling below stays unambiguous.
            return NSRect(x: Self.highlightHorizontalInset,
                          y: CGFloat(index) * Self.rowHeight + Self.highlightVerticalInset,
                          width: bounds.width - 2 * Self.highlightHorizontalInset,
                          height: Self.rowHeight - 2 * Self.highlightVerticalInset)
        }
        // Expand by up to rectFillPadding, capped so the card keeps highlightVerticalInset
        // of air from the bar edges; fonts taller than the bar get no air (pre-existing edge).
        let insetY = min(rectFillPadding,
                         max(0, (bounds.height - itemSizes[index].height) / 2 - Self.highlightVerticalInset))
        return contentRect(at: index).insetBy(dx: -rectFillPadding, dy: -insetY)
    }

    /// Indices of the items whose highlight rect overlaps `rect` (touching edges don't count,
    /// as neighbouring highlights share an edge). Offsets are sorted, so the first candidate
    /// is found by binary search and the scan stops past the right edge.
    func visibleRange(in rect: NSRect) -> Range<Int> {
        if isVerticalLayout {
            // Fixed-height rows: the rows overlapping `rect` vertically (top-down, flipped).
            let first = max(0, Int((rect.minY / Self.rowHeight).rounded(.down)))
            let end = min(drawList.count, Int((rect.maxY / Self.rowHeight).rounded(.up)))
            return first ..< max(first, end)
        }

        var low = 0
        var high = itemSizes.count
        while low < high {
            let mid = (low + high) / 2
            if highlightRect(at: mid).maxX <= rect.minX {
                low = mid + 1
            } else {
                high = mid
            }
        }

        var end = low
        while end < itemSizes.count && highlightRect(at: end).minX < rect.maxX {
            end += 1
        }
        return low ..< end
    }

    /// Icon of the item at `index`. Text offsets are fractional, and an icon straddling
    /// device pixels gets resampled and looks soft, so snap it to the backing grid. Text
    /// keeps its subpixel position.
    func iconRect(at index: Int) -> NSRect {
        let originX = isVerticalLayout ? rectFillPadding : itemOffsets[index]
        let originY = isVerticalLayout
            ? CGFloat(index) * Self.rowHeight + (Self.rowHeight - iconSide) / 2
            : (bounds.height - iconSide) / 2
        let rect = NSRect(x: originX, y: originY, width: iconSide, height: iconSide)
        return backingAlignedRect(rect, options: .alignAllEdgesNearest)
    }

    override func draw(_ dirtyRect: NSRect) {
        let textAttributes: [NSAttributedString.Key: Any] = [
            .font: appearanceManager.currentFont,
            .foregroundColor: appearanceManager.resultsTextColor
        ]

        NSGraphicsContext.current?.imageInterpolation = .high

        for i in visibleRange(in: dirtyRect) {
            if selectedIndexValue == i {
                appearanceManager.selectionHighlightColor.setFill()
                NSBezierPath(roundedRect: highlightRect(at: i),
                             xRadius: Self.highlightCornerRadius, yRadius: Self.highlightCornerRadius).fill()
            }

            var textRect = contentRect(at: i)
            if let iconURL = itemIconURLs[i] {
                IconCache.shared.icon(for: iconURL).draw(in: iconRect(at: i), from: .zero,
                                                        operation: .sourceOver, fraction: 1,
                                                        respectFlipped: true, hints: nil)
                textRect.origin.x += iconSide + iconSpacing
                textRect.size.width -= iconSide + iconSpacing
            }

            (drawList[i].name as NSString).draw(in: textRect, withAttributes: textAttributes)
        }
    }
}
