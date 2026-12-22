import XCTest
@testable import dmenu_mac

// Vertical-layout tests live in their own file to keep ResultsViewTests.swift
// under SwiftLint's 400-line file_length limit. They remain an extension of
// ResultsViewTests so they share its setUp/tearDown and helpers; SwiftLint's
// type_body_length ignores extensions, so the class body stays compact too.

extension ResultsViewTests {
    // MARK: - Vertical layout

    func testVerticalLayoutStacksRowsWithoutGrowingWidth() {
        withListLayout(.vertical) {
            let widthBefore = view.frame.width
            view.list = items("a", "b", "c")

            XCTAssertEqual(view.frame.width, widthBefore, accuracy: 0.0001,
                           "A standalone view has no clip to span")
            XCTAssertEqual(view.frame.height, 3 * ResultsView.rowHeight, accuracy: 0.0001)
        }
    }

    func testVerticalDocumentGrowsWithEveryItem() {
        withListLayout(.vertical) {
            view.list = items("a", "b", "c", "d", "e", "f", "g", "h", "i", "j")
            XCTAssertEqual(view.frame.height, 10 * ResultsView.rowHeight, accuracy: 0.0001,
                           "The cap applies to the window, not the document")
        }
    }

    func testRevealRectIsRowBandSoWrapsRestAtDocumentEdges() {
        withListLayout(.vertical) {
            view.list = items("a", "b", "c")
            // The reveal rect spans the full row band, so minimal reveal keeps the card one
            // inset inside the clip edge and the document-edge clamps park first/last rows
            // at the resting offsets instead of leaving them flush with a clip edge.
            XCTAssertEqual(view.revealRect(at: 0).minY, 0, accuracy: 0.0001)
            XCTAssertEqual(view.revealRect(at: 1).minY, ResultsView.rowHeight, accuracy: 0.0001)
            XCTAssertEqual(view.revealRect(at: 1).maxY, 2 * ResultsView.rowHeight, accuracy: 0.0001)
            XCTAssertEqual(view.revealRect(at: 2).maxY, 3 * ResultsView.rowHeight, accuracy: 0.0001)
        }
    }

    func testVerticalSelectedRectMovesDownOneRow() {
        withListLayout(.vertical) {
            view.list = items("a", "b", "c")
            let firstRect = view.selectedRect
            view.selectedIndex = 1
            let secondRect = view.selectedRect

            let inset = ResultsView.highlightVerticalInset
            XCTAssertEqual(firstRect.minY, inset, accuracy: 0.0001, "Row 0 sits at the top (flipped)")
            XCTAssertEqual(secondRect.minY, ResultsView.rowHeight + inset, accuracy: 0.0001)
            XCTAssertEqual(secondRect.maxY, 2 * ResultsView.rowHeight - inset, accuracy: 0.0001)
            XCTAssertEqual(secondRect.width,
                           view.bounds.width - 2 * ResultsView.highlightHorizontalInset, accuracy: 0.0001)
        }
    }

    func testVerticalVisibleRangeCoversIntersectingRows() {
        withListLayout(.vertical) {
            view.list = items("a", "b", "c", "d", "e")

            XCTAssertEqual(view.visibleRange(in: NSRect(x: 0, y: ResultsView.rowHeight,
                                                        width: 100, height: ResultsView.rowHeight)), 1 ..< 2)
            // A rect straddling a row edge covers both rows; touching edges don't count.
            XCTAssertEqual(view.visibleRange(in: NSRect(x: 0, y: ResultsView.rowHeight - 5,
                                                        width: 100, height: 10)), 0 ..< 2)
            XCTAssertTrue(view.visibleRange(in: NSRect(x: 0, y: 5 * ResultsView.rowHeight,
                                                      width: 100, height: 10)).isEmpty,
                          "Past the last row nothing is visible")
        }
    }

    func testInvalidateLayoutReReadsListLayout() {
        view.list = items("a", "b")
        let horizontalHeight = view.frame.height

        withListLayout(.vertical) {
            view.invalidateLayout()
            XCTAssertEqual(view.frame.height, 2 * ResultsView.rowHeight, accuracy: 0.0001)
        }
    }

    func testHorizontalLayoutDoesNotKeepStaleVerticalHeight() {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 30))
        scroll.borderType = .noBorder
        scroll.documentView = view

        withListLayout(.vertical) {
            view.list = items("a", "b", "c")
            XCTAssertEqual(view.frame.height, 3 * ResultsView.rowHeight, accuracy: 0.0001)
        }

        // Back to horizontal: the bar height is the clip's, not the stale multi-row one.
        view.invalidateLayout()
        XCTAssertEqual(view.frame.height, 30, accuracy: 0.0001)
    }
}
