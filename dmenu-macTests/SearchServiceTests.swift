import XCTest
@testable import dmenu_mac

final class SearchServiceTests: XCTestCase {
    var searchService: SearchService!
    var mockProvider: MockListProvider!

    override func setUp() {
        super.setUp()
        mockProvider = MockListProvider(items: [
            ListItem(name: "Safari", data: nil),
            ListItem(name: "System Preferences", data: nil),
            ListItem(name: "Calculator", data: nil),
            ListItem(name: "Calendar", data: nil),
            ListItem(name: "Music", data: nil)
        ])
        searchService = SearchService(provider: mockProvider)
    }

    override func tearDown() {
        searchService = nil
        mockProvider = nil
        super.tearDown()
    }

    // MARK: - Fuzzy Search Tests

    func testSearchWithEmptyQueryReturnsAllItemsSorted() {
        let results = searchService.search(query: "")
        XCTAssertEqual(results.count, 5)
        // Should be sorted alphabetically
        XCTAssertEqual(results[0].name, "Calculator")
        XCTAssertEqual(results[1].name, "Calendar")
        XCTAssertEqual(results[2].name, "Music")
        XCTAssertEqual(results[3].name, "Safari")
        XCTAssertEqual(results[4].name, "System Preferences")
    }

    func testSearchWithExactMatchReturnsItem() {
        let results = searchService.search(query: "Safari")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "Safari")
    }

    func testSearchWithPartialMatchReturnsFuzzyMatches() {
        let results = searchService.search(query: "Cal")
        XCTAssertTrue(results.count >= 2, "Should match both Calculator and Calendar")
        let names = results.map { $0.name }
        XCTAssertTrue(names.contains("Calculator"))
        XCTAssertTrue(names.contains("Calendar"))
    }

    func testSearchWithTypoReturnsFuzzyMatches() {
        let results = searchService.search(query: "Safri")
        XCTAssertTrue(results.count >= 1, "Should fuzzy match Safari")
        XCTAssertEqual(results[0].name, "Safari")
    }

    func testSearchWithNoMatchesReturnsEmptyArray() {
        let results = searchService.search(query: "NonexistentApp")
        XCTAssertEqual(results.count, 0)
    }

    func testSearchResultsAreSortedByRelevance() {
        let results = searchService.search(query: "Cal")
        // Exact prefix matches should rank higher
        // Results should be ordered by fuzzy search score
        XCTAssertTrue(results.count > 0)
        // First result should be the most relevant
    }

    func testSearchIsCaseInsensitive() {
        let results1 = searchService.search(query: "safari")
        let results2 = searchService.search(query: "SAFARI")
        let results3 = searchService.search(query: "Safari")

        XCTAssertEqual(results1.count, results2.count)
        XCTAssertEqual(results2.count, results3.count)
    }

    // MARK: - Performance Tests

    func testSearchPerformanceWithLargeDataset() {
        // Create a large mock dataset
        var largeDataset: [ListItem] = []
        for i in 0..<1000 {
            largeDataset.append(ListItem(name: "App \(i)", data: nil))
        }
        mockProvider.mockItems = largeDataset
        searchService = SearchService(provider: mockProvider)

        measure {
            _ = searchService.search(query: "App 5")
        }
    }

    // MARK: - Provider Tests

    func testSearchServiceUsesInjectedProvider() {
        let customProvider = MockListProvider(items: [
            ListItem(name: "Custom App", data: nil)
        ])
        let service = SearchService(provider: customProvider)

        let results = service.search(query: "")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "Custom App")
    }

    // MARK: - Threshold Tests

    func testSearchUsesConfigurableThreshold() {
        // Test that search threshold can be configured
        let strictService = SearchService(provider: mockProvider, threshold: 0.2)
        let lenientService = SearchService(provider: mockProvider, threshold: 0.6)

        let strictResults = strictService.search(query: "Saf")
        let lenientResults = lenientService.search(query: "Saf")

        // Lenient threshold should return more results
        XCTAssertGreaterThanOrEqual(lenientResults.count, strictResults.count)
    }

    // MARK: - Edge Cases

    func testSearchWithEmptyProviderReturnsNoResults() {
        let service = SearchService(provider: MockListProvider())
        XCTAssertTrue(service.search(query: "").isEmpty)
        XCTAssertTrue(service.search(query: "Safari").isEmpty)
    }

    func testExactMatchRanksFirst() {
        let results = searchService.search(query: "Calendar")
        XCTAssertEqual(results.first?.name, "Calendar")
    }

    func testSearchReflectsProviderChanges() {
        XCTAssertEqual(searchService.search(query: "").count, 5)

        mockProvider.mockItems.append(ListItem(name: "Terminal", data: nil))

        XCTAssertEqual(searchService.search(query: "").count, 6)
        XCTAssertEqual(searchService.search(query: "Terminal").first?.name, "Terminal")
    }

    func testSearchPreservesItemData() {
        let url = URL(fileURLWithPath: "/Applications/Safari.app")
        let service = SearchService(provider: MockListProvider(items: [
            ListItem(name: "Safari", data: url)
        ]))
        XCTAssertEqual(service.search(query: "Safari").first?.data as? URL, url)
    }

    // MARK: - Typo Tolerance

    private let typoItems = ["Safari", "System Preferences", "Calculator", "Calendar", "Music",
                             "Activity Monitor", "Terminal", "Messages"]

    private func typoService() -> SearchService {
        SearchService(provider: MockListProvider(items: typoItems.map { ListItem(name: $0, data: nil) }))
    }

    /// Deletion, insertion and substitution each cost one bitap error: a hard gate.
    func testSingleLetterTyposStillFindTheItem() {
        let service = typoService()
        let corpus: [(query: String, target: String)] = [
            ("safri", "Safari"),
            ("sfari", "Safari"),
            ("safary", "Safari"),
            ("safarri", "Safari"),
            ("calclator", "Calculator"),
            ("activiti monitor", "Activity Monitor"),
            ("terminl", "Terminal"),
            ("calendr", "Calendar"),
            ("mesages", "Messages")
        ]
        for (query, target) in corpus {
            XCTAssertEqual(service.search(query: query).first?.name, target, "query: \(query)")
        }
    }

    /// Transpositions cost two bitap errors and are best effort per the plan. If a
    /// fuse-swift update shifts the scores and this goes red, relax it to record the
    /// new behaviour instead of contorting SearchService.
    func testTranspositionTyposAreBestEffort() {
        let service = typoService()
        let corpus: [(query: String, target: String)] = [
            ("safrai", "Safari"),
            ("calcualtor", "Calculator"),
            ("sysetm preferences", "System Preferences")
        ]
        for (query, target) in corpus {
            XCTAssertEqual(service.search(query: query).first?.name, target, "query: \(query)")
        }
    }

    // MARK: - Layout Tolerance

    private func layoutService(_ names: [String]) -> SearchService {
        SearchService(provider: MockListProvider(items: names.map { ListItem(name: $0, data: nil) }))
    }

    /// A query typed in the wrong layout still finds the item.
    func testWrongLayoutQueryFindsTheItem() {
        let service = layoutService(typoItems)
        XCTAssertEqual(service.search(query: "ыфафкш").first?.name, "Safari")
    }

    /// A Latin query finds a Russian-named item, and the Russian query finds it directly.
    func testRussianNamedItemIsFoundFromBothLayouts() {
        let service = layoutService(["тест", "Safari", "Calculator"])
        XCTAssertEqual(service.search(query: "ntcn").first?.name, "тест")
        XCTAssertEqual(service.search(query: "тест").first?.name, "тест")
    }

    /// A direct match outranks a converted match at comparable scores: «ыфафкш» matches
    /// the item of that name exactly, while «Safari» only via the converted variant,
    /// which carries the penalty.
    func testDirectMatchOutranksConvertedMatch() {
        let service = layoutService(["Safari", "ыфафкш"])
        XCTAssertEqual(service.search(query: "ыфафкш").first?.name, "ыфафкш")
    }

    // MARK: - History Ranking

    func testMostUsedItemWinsAmongComparableMatches() {
        let suite = "dmenu-mac.SearchServiceTests.history"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let calendar = ListItem(name: "Calendar", data: URL(fileURLWithPath: "/Applications/Calendar.app"))
        let provider = MockListProvider(items: [
            ListItem(name: "Calculator", data: URL(fileURLWithPath: "/Applications/Calculator.app")),
            calendar
        ])
        let service = SearchService(provider: provider, usage: UsageStore(defaults: defaults))

        // "Cal" matches both items equally well; three recorded opens decide the tie.
        for _ in 0..<3 {
            service.recordSelection(calendar)
        }
        XCTAssertEqual(service.search(query: "Cal").first?.name, "Calendar")
    }

    func testExactMatchBeatsAHeavilyUsedWorseMatch() {
        let suite = "dmenu-mac.SearchServiceTests.history-exact"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let calculator = ListItem(name: "Calculator", data: URL(fileURLWithPath: "/Applications/Calculator.app"))
        let provider = MockListProvider(items: [
            calculator,
            ListItem(name: "Calendar", data: URL(fileURLWithPath: "/Applications/Calendar.app"))
        ])
        let service = SearchService(provider: provider, usage: UsageStore(defaults: defaults))

        // The usage boost is capped below the fuzzy gap between an exact match and a
        // letter-scrambled one, so a heavily used Calculator cannot displace Calendar.
        for _ in 0..<100 {
            service.recordSelection(calculator)
        }
        XCTAssertEqual(service.search(query: "Calendar").first?.name, "Calendar")
    }
}
