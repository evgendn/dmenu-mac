import XCTest
@testable import dmenu_mac

final class LayoutTransliteratorTests: XCTestCase {
    /// The plan's example pairs, converted in both directions.
    func testPlanExamplesConvertBothWays() {
        XCTAssertEqual(LayoutTransliterator.convert("ыфафкш"), "safari")
        XCTAssertEqual(LayoutTransliterator.convert("safari"), "ыфафкш")
        XCTAssertEqual(LayoutTransliterator.convert("привет"), "ghbdtn")
        XCTAssertEqual(LayoutTransliterator.convert("ghbdtn"), "привет")
        XCTAssertEqual(LayoutTransliterator.convert("ntcn"), "тест")
        XCTAssertEqual(LayoutTransliterator.convert("тест"), "ntcn")
    }

    func testRoundTripIsIdentity() {
        for text in ["safari", "ыфафкш", "Calculator", "Калькулятор", "ghbdtn привет"] {
            XCTAssertEqual(LayoutTransliterator.convert(LayoutTransliterator.convert(text)), text)
        }
    }

    func testCaseIsPreserved() {
        XCTAssertEqual(LayoutTransliterator.convert("Safari"), "Ыфафкш")
        XCTAssertEqual(LayoutTransliterator.convert("SAFARI"), "ЫФАФКШ")
        XCTAssertEqual(LayoutTransliterator.convert("ЫФАФКШ"), "SAFARI")
    }

    /// Digits, spaces and punctuation, plus the letters that live on punctuation
    /// keys (х ъ ж э б ю) and ё, have no mapping and pass through unchanged.
    func testUnmappedCharactersPassThroughUnchanged() {
        XCTAssertEqual(LayoutTransliterator.convert("123 !@# "), "123 !@# ")
        XCTAssertEqual(LayoutTransliterator.convert("хъжэбюё"), "хъжэбюё")
        XCTAssertEqual(LayoutTransliterator.convert(""), "")
    }

    func testMixedQueryConvertsPerCharacter() {
        XCTAssertEqual(LayoutTransliterator.convert("ghbdtn привет"), "привет ghbdtn")
    }
}
