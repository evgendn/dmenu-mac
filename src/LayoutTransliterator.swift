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

import Foundation

/// Converts text between US QWERTY and Russian ЙЦУКЕН by key position, so a query
/// typed in the wrong keyboard layout still finds its item.
enum LayoutTransliterator {
    /// Key positions shared by US QWERTY and Russian ЙЦУКЕН, letters only, lowercase.
    /// shortcut: letters that live on punctuation keys (х ъ ж э б ю) and ё are not
    /// covered, nor are other layouts; extend the table if it ever matters.
    private static let keyMap: [Character: Character] = [
        "q": "й", "w": "ц", "e": "у", "r": "к", "t": "е", "y": "н", "u": "г",
        "i": "ш", "o": "щ", "p": "з", "a": "ф", "s": "ы", "d": "в", "f": "а",
        "g": "п", "h": "р", "j": "о", "k": "л", "l": "д", "z": "я", "x": "ч",
        "c": "с", "v": "м", "b": "и", "n": "т", "m": "ь"
    ]

    private static let reverseKeyMap: [Character: Character] =
        Dictionary(uniqueKeysWithValues: keyMap.map { ($0.value, $0.key) })

    /// Per character, both directions, case preserved. Characters without a mapping
    /// (digits, spaces, punctuation, unmapped letters) pass through unchanged.
    static func convert(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            let letter = String(character)
            let lower = letter.lowercased()
            guard lower.count == 1, let lowerCharacter = lower.first,
                  let mapped = keyMap[lowerCharacter] ?? reverseKeyMap[lowerCharacter] else {
                result.append(character)
                continue
            }
            result.append(letter.uppercased() == letter ? String(mapped).uppercased() : String(mapped))
        }
        return result
    }
}
