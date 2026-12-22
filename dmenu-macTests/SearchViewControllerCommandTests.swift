import Carbon
import XCTest
@testable import dmenu_mac

/// Exercises keyboard handling without loading the storyboard: outlets are injected via KVC.
final class SearchViewControllerCommandTests: XCTestCase {
    var viewController: SearchViewController!
    var mockProvider: MockListProvider!
    var searchText: InputField!
    var resultsView: ResultsView!
    private var snapshot: AppearanceDefaultsSnapshot!

    override func setUp() {
        super.setUp()
        snapshot = AppearanceDefaultsSnapshot()
        AppearanceDefaultsSnapshot.clear()
        // Most tests below exercise the horizontal layout (original dmenu keys: Tab/→
        // navigate; ↑/↓ and ctrl+j/k/n/p are inert).
        AppearanceManager.shared.listLayout = .horizontal
        mockProvider = MockListProvider(items: [
            ListItem(name: "Safari", data: nil),
            ListItem(name: "Calculator", data: nil),
            ListItem(name: "Calendar", data: nil)
        ])
        searchText = InputField()
        resultsView = ResultsView(frame: NSRect(x: 0, y: 0, width: 400, height: 30))

        viewController = SearchViewController()
        viewController.setValue(searchText, forKey: "searchText")
        viewController.setValue(resultsView, forKey: "resultsText")
        viewController.listProvider = mockProvider
        viewController.searchService = SearchService(provider: mockProvider)
        // A non-empty prompt keeps closeApp() from hiding the test host.
        viewController.promptValue = "prompt"
        viewController.clearFields()
    }

    override func tearDown() {
        viewController = nil
        mockProvider = nil
        searchText = nil
        resultsView = nil
        snapshot.restore()
        super.tearDown()
    }

    @discardableResult
    private func send(_ selector: Selector) -> Bool {
        viewController.control(NSTextField(), textView: NSTextView(), doCommandBy: selector)
    }

    private func withListLayout(_ layout: ListLayout, _ body: () -> Void) {
        let defaults = AppearanceManager.appDefaults
        let key = UserDefaults.AppearanceKeys.listLayout
        let saved = defaults.object(forKey: key)
        defer {
            if let saved = saved {
                defaults.set(saved, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        AppearanceManager.shared.listLayout = layout
        body()
    }

    /// Wires the field's navigation closure the way `applyLayout` does per layout.
    private func installNavigation() {
        searchText.onMoveSelection = viewController.navigationHandler()
    }

    private func ctrlKey(_ keyCode: Int) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .control, timestamp: 0,
                         windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
                         isARepeat: false, keyCode: UInt16(keyCode))!
    }

    private func type(_ text: String) {
        searchText.stringValue = text
        viewController.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
    }

    // MARK: - clearFields

    func testClearFieldsShowsPromptAndAllItemsSorted() {
        XCTAssertEqual(searchText.stringValue, "prompt")
        XCTAssertEqual(resultsView.list.map { $0.name }, ["Calculator", "Calendar", "Safari"])
    }

    func testClearFieldsWithoutSearchServiceShowsNoItems() {
        viewController.searchService = nil
        viewController.clearFields()
        XCTAssertTrue(resultsView.list.isEmpty)
    }

    // MARK: - Typing

    func testTypingFiltersResults() {
        type("Safari")
        XCTAssertEqual(resultsView.list.map { $0.name }, ["Safari"])
    }

    func testTypingWithoutMatchesClearsResults() {
        type("zzzzzzzzzz")
        XCTAssertTrue(resultsView.list.isEmpty)
    }

    func testClearingTextRestoresFullList() {
        type("Safari")
        type("")
        XCTAssertEqual(resultsView.list.count, 3)
        XCTAssertEqual(searchText.stringValue, "prompt")
    }

    // MARK: - Navigation (horizontal: original dmenu keys)

    func testTabAdvancesSelection() {
        XCTAssertTrue(send(#selector(NSResponder.insertTab(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 1)
    }

    func testBacktabWrapsToLastItem() {
        XCTAssertTrue(send(#selector(NSResponder.insertBacktab(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 2)
    }

    func testTabWrapsToFirstItem() {
        resultsView.selectedIndex = 2
        send(#selector(NSResponder.insertTab(_:)))
        XCTAssertEqual(resultsView.selectedIndex, 0)
    }

    func testArrowRightNavigatesAndLeftMovesBackInHorizontalMode() {
        XCTAssertTrue(send(#selector(NSResponder.moveRight(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 1)
        XCTAssertTrue(send(#selector(NSResponder.moveLeft(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 0)
    }

    func testUpDownArrowsDoNotNavigateInHorizontalMode() {
        XCTAssertFalse(send(#selector(NSResponder.moveDown(_:))))
        XCTAssertFalse(send(#selector(NSResponder.moveUp(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 0)
    }

    func testCtrlKeysDoNotNavigateInHorizontalMode() {
        installNavigation()
        XCTAssertNil(searchText.onMoveSelection, "Horizontal leaves ctrl+j/k/n/p to the field editor")

        XCTAssertFalse(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_J)))
        XCTAssertFalse(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_K)))
        XCTAssertEqual(resultsView.selectedIndex, 0)
    }

    func testNavigationWithNoResultsDoesNotCrash() {
        type("zzzzzzzzzz")

        XCTAssertFalse(send(#selector(NSResponder.moveDown(_:))))
        XCTAssertTrue(send(#selector(NSResponder.insertTab(_:))))
        XCTAssertEqual(resultsView.selectedIndex, 0)
    }

    func testNavigationMovesSelectionHighlight() {
        let firstRect = resultsView.selectedRect
        send(#selector(NSResponder.insertTab(_:)))
        XCTAssertEqual(resultsView.selectedIndex, 1)
        XCTAssertGreaterThan(resultsView.selectedRect.minX, firstRect.minX)
    }

    // MARK: - Enter / Escape

    func testInsertNewlinePerformsActionOnSelectedItem() {
        resultsView.selectedIndex = 1

        XCTAssertTrue(send(#selector(NSResponder.insertNewline(_:))))

        XCTAssertEqual(mockProvider.actionCallCount, 1)
        XCTAssertEqual(mockProvider.lastActionedItem?.name, "Calendar")
    }

    func testInsertNewlineResetsFieldsAfterAction() {
        type("Safari")
        send(#selector(NSResponder.insertNewline(_:)))
        XCTAssertEqual(searchText.stringValue, "prompt")
        XCTAssertEqual(resultsView.list.count, 3)
    }

    func testInsertNewlineWithNoResultsActsOnTypedInput() {
        type("mpv test.mp4")
        XCTAssertTrue(resultsView.list.isEmpty)

        XCTAssertTrue(send(#selector(NSResponder.insertNewline(_:))))

        XCTAssertEqual(mockProvider.actionCallCount, 0)
        XCTAssertEqual(mockProvider.inputActions, ["mpv test.mp4"])
        XCTAssertEqual(searchText.stringValue, "prompt")
    }

    func testInsertNewlinePrefersSelectedItemOverTypedInput() {
        type("Safari")
        send(#selector(NSResponder.insertNewline(_:)))
        XCTAssertEqual(mockProvider.lastActionedItem?.name, "Safari")
        XCTAssertTrue(mockProvider.inputActions.isEmpty)
    }

    func testSubmitPreferringTypedInputIgnoresMatches() {
        type("Safari")
        viewController.submit(preferTypedInput: true)
        XCTAssertEqual(mockProvider.actionCallCount, 0)
        XCTAssertEqual(mockProvider.inputActions, ["Safari"])
    }

    func testPlainEnterUsesOpenAction() {
        send(#selector(NSResponder.insertNewline(_:)))
        XCTAssertEqual(mockProvider.lastAction, .open)
    }

    func testAlternateActionGoesToSelectedItem() {
        type("Safari")
        viewController.submit(preferTypedInput: false, action: .reveal)
        XCTAssertEqual(mockProvider.lastAction, .reveal)
        XCTAssertEqual(mockProvider.lastActionedItem?.name, "Safari")
        XCTAssertEqual(searchText.stringValue, "prompt")
    }

    func testAlternateActionIgnoresTypedInputWithoutMatches() {
        type("mpv test.mp4")
        viewController.submit(preferTypedInput: false, action: .copyPath)
        XCTAssertTrue(mockProvider.inputActions.isEmpty)
        XCTAssertEqual(mockProvider.actionCallCount, 0)
        XCTAssertEqual(searchText.stringValue, "mpv test.mp4", "Menu stays open")
    }

    func testNoCustomIgnoresTypedInputWithoutMatches() {
        viewController.allowCustomInput = false
        type("zzzzzzzzzz")

        send(#selector(NSResponder.insertNewline(_:)))

        XCTAssertTrue(mockProvider.inputActions.isEmpty)
        XCTAssertEqual(mockProvider.actionCallCount, 0)
        XCTAssertEqual(searchText.stringValue, "zzzzzzzzzz", "Menu stays open")
    }

    func testNoCustomShiftEnterActsOnSelectedItem() {
        viewController.allowCustomInput = false
        type("Safari")

        viewController.submit(preferTypedInput: true)

        XCTAssertTrue(mockProvider.inputActions.isEmpty)
        XCTAssertEqual(mockProvider.lastActionedItem?.name, "Safari")
    }

    func testSubmitIgnoresUntouchedPrompt() {
        viewController.submit(preferTypedInput: true)
        XCTAssertTrue(mockProvider.inputActions.isEmpty)
    }

    func testSubmitIgnoresBlankInput() {
        type("   ")
        resultsView.clear()
        viewController.submit(preferTypedInput: false)
        XCTAssertTrue(mockProvider.inputActions.isEmpty)
        XCTAssertEqual(mockProvider.actionCallCount, 0)
    }

    func testCancelOperationClearsFieldsWithoutAction() {
        type("Safari")

        XCTAssertTrue(send(#selector(NSResponder.cancelOperation(_:))))

        XCTAssertEqual(mockProvider.actionCallCount, 0)
        XCTAssertEqual(searchText.stringValue, "prompt")
        XCTAssertEqual(resultsView.list.count, 3)
    }

    func testUnhandledCommandReturnsFalse() {
        XCTAssertFalse(send(#selector(NSResponder.moveDown(_:))))
        XCTAssertFalse(send(#selector(NSResponder.deleteBackward(_:))))
    }

}

extension SearchViewControllerCommandTests {
    // SwiftLint's type_body_length ignores extensions, so the vertical-layout
    // tests live here to keep the class body under the limit.

    // MARK: - Vertical navigation

    func testCtrlJAndCtrlNMoveToNextResult() {
        withListLayout(.vertical) {
            installNavigation()

            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_J)))
            XCTAssertEqual(resultsView.selectedIndex, 1)
            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_N)))
            XCTAssertEqual(resultsView.selectedIndex, 2)
        }
    }

    func testCtrlKAndCtrlPMoveToPreviousResultWrappingAround() {
        withListLayout(.vertical) {
            installNavigation()

            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_K)))
            XCTAssertEqual(resultsView.selectedIndex, 2)
            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_P)))
            XCTAssertEqual(resultsView.selectedIndex, 1)
        }
    }

    func testUpDownArrowsNavigateInVerticalMode() {
        withListLayout(.vertical) {
            XCTAssertTrue(send(#selector(NSResponder.moveDown(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 1)
            XCTAssertTrue(send(#selector(NSResponder.moveUp(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testMoveDownWrapsToFirstItemInVerticalMode() {
        withListLayout(.vertical) {
            resultsView.selectedIndex = 2
            XCTAssertTrue(send(#selector(NSResponder.moveDown(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testArrowKeysDoNotNavigateInVerticalMode() {
        withListLayout(.vertical) {
            XCTAssertFalse(send(#selector(NSResponder.moveLeft(_:))))
            XCTAssertFalse(send(#selector(NSResponder.moveRight(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testTabIsSwallowedWithoutNavigatingInVerticalMode() {
        withListLayout(.vertical) {
            XCTAssertTrue(send(#selector(NSResponder.insertTab(_:))))
            XCTAssertTrue(send(#selector(NSResponder.insertBacktab(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testArrowsWithEmptyListAreSwallowedInVerticalMode() {
        withListLayout(.vertical) {
            type("zzzzzzzzzz")
            XCTAssertTrue(resultsView.list.isEmpty)

            XCTAssertTrue(send(#selector(NSResponder.moveDown(_:))))
            XCTAssertTrue(send(#selector(NSResponder.moveUp(_:))))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testCtrlNavigationWithNoResultsDoesNotCrash() {
        withListLayout(.vertical) {
            installNavigation()
            type("zzzzzzzzzz")
            XCTAssertTrue(resultsView.list.isEmpty)

            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_J)))
            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_N)))
            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_K)))
            XCTAssertTrue(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_P)))
            XCTAssertEqual(resultsView.selectedIndex, 0)
        }
    }

    func testCtrlKeysFallThroughWithoutNavigationHandler() {
        // No handler installed (InputField's contract; the app installs one in vertical
        // mode via applyLayout), so ctrl+j keeps its editing meaning.
        XCTAssertFalse(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_J)))
        XCTAssertFalse(searchText.performKeyEquivalent(with: ctrlKey(kVK_ANSI_K)))
    }
}
