/*
 * Copyright (c) 2025 Jose Pereira <onaips@gmail.com>.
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

import Foundation
import Fuse

/**
 * Service class responsible for performing fuzzy search on list items
 * Separates search logic from view controller
 */
class SearchService {
    private let provider: ListProvider
    private let threshold: Double
    private let fuse: Fuse
    private let usage: UsageStore?

    /// Most a usage history can lower a fuzzy score (0 is a perfect match), so a much
    /// better match still beats a frequently used one.
    static let maxUsageBoost = 0.30

    /// Fuse's own default. Loose enough that a single-letter typo still matches,
    /// strict enough that nonsense finds nothing.
    static let defaultThreshold = 0.6

    /// Small score penalty on matches from the layout-converted query variant, so a
    /// direct match wins close races.
    static let layoutMatchPenalty = 0.05

    init(provider: ListProvider, threshold: Double = defaultThreshold, usage: UsageStore? = nil) {
        self.provider = provider
        self.threshold = threshold
        self.fuse = Fuse(threshold: threshold)
        self.usage = usage
    }

    /// Remembers a selection so it ranks higher next time.
    func recordSelection(_ item: ListItem) {
        usage?.record(item)
    }

    /**
     * Performs fuzzy search on items from the provider
     * - Parameter query: Search query string
     * - Returns: Array of matching items sorted by relevance
     */
    func search(query: String) -> [ListItem] {
        let items = provider.get()
        usage?.reload()

        // Empty query returns most used items first, then the rest alphabetically
        if query.isEmpty {
            return items
                .map { Ranked(item: $0, score: 0, usage: usage?.score(for: $0) ?? 0) }
                .sorted(by: SearchService.ranks)
                .map { $0.item }
        }

        // Shortcuts such as "g <query>". Only found when the QueryListProvider is the outermost provider,
        // i.e. not wrapped by another provider such as CompositeListProvider.
        let queryItems = (provider as? QueryListProvider)?.items(for: query) ?? QueryItems()

        // A query may arrive in the wrong keyboard layout («ыфафкш» for «safari»), so
        // also search the layout-converted variant.
        let convertedQuery = LayoutTransliterator.convert(query)
        let variants: [(query: String, penalty: Double)] = convertedQuery == query
            ? [(query, 0)]
            : [(query, 0), (convertedQuery, SearchService.layoutMatchPenalty)]

        // Merge by the item's index in the provider (not its name — piped menus can
        // contain duplicate lines), keeping the best score per item.
        var bestScores: [Int: Ranked] = [:]
        for variant in variants {
            let pattern = fuse.createPattern(from: variant.query)
            for (index, item) in items.enumerated() {
                guard let result = fuse.search(pattern, in: item.name) else { continue }
                let itemUsage = usage?.score(for: item) ?? 0
                let ranked = Ranked(item: item,
                                    score: result.score - SearchService.usageBoost(itemUsage) + variant.penalty,
                                    usage: itemUsage)
                if let previous = bestScores[index], previous.score <= ranked.score { continue }
                bestScores[index] = ranked
            }
        }

        // Sort by score (lower is better) and return items
        let matches = bestScores.values
            .sorted(by: SearchService.ranks)
            .map { $0.item }
        return queryItems.afterMatches ? matches + queryItems.items : queryItems.items + matches
    }

    /// Grows with usage but flattens out: 1 use ≈ 0.08, 7 uses ≈ 0.24, capped at maxUsageBoost.
    static func usageBoost(_ usage: Double) -> Double {
        guard usage > 0 else { return 0 }
        return min(maxUsageBoost, 0.08 * log2(1 + usage))
    }

    private struct Ranked {
        let item: ListItem
        /// Fuzzy score minus the usage boost, plus the layout-variant penalty; lower is better.
        let score: Double
        let usage: Double
    }

    private static func ranks(_ lhs: Ranked, _ rhs: Ranked) -> Bool {
        if lhs.score != rhs.score { return lhs.score < rhs.score }
        if lhs.usage != rhs.usage { return lhs.usage > rhs.usage }
        return lhs.item.name < rhs.item.name
    }
}
