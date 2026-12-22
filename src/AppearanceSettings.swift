/*
 * Copyright (c) 2023 Jose Pereira <onaips@gmail.com>.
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

// MARK: - UserDefaults Keys
extension UserDefaults {
    enum AppearanceKeys {
        static let searchTextColor = "appearance.searchTextColor"
        static let resultsTextColor = "appearance.resultsTextColor"
        static let selectionHighlightColor = "appearance.selectionHighlightColor"
        static let windowBackgroundColor = "appearance.windowBackgroundColor"
        static let windowOpacity = "appearance.windowOpacity"
        static let fontName = "appearance.fontName"
        static let fontSize = "appearance.fontSize"
        static let windowPosition = "appearance.windowPosition"
        static let screenSelection = "appearance.screenSelection"
        static let showIcons = "appearance.showIcons"
        static let listLayout = "appearance.listLayout"
    }
}

// MARK: - Window Position
enum WindowPosition: String, CaseIterable {
    case top
    case bottom
    case center

    var title: String {
        switch self {
        case .top: return "Top"
        case .bottom: return "Bottom"
        case .center: return "Center"
        }
    }
}

// MARK: - List Layout
/// How results are presented: one horizontal row beside the field (dmenu-style) or one
/// row per result (Spotlight-style). Layout and navigation keys switch together.
enum ListLayout: String, CaseIterable {
    case horizontal
    case vertical

    var title: String {
        switch self {
        case .horizontal: return "Horizontal"
        case .vertical: return "Vertical"
        }
    }
}

// MARK: - Appearance Manager
class AppearanceManager {
    static let shared = AppearanceManager()

    /// The app's defaults, or a throwaway suite under tests so they never touch the user's real settings.
    static let appDefaults: UserDefaults = makeAppDefaults(
        testing: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil)

    /// Split out so tests can pin the defaults contract: outside tests this must be `.standard`,
    /// or appearance changes would silently stop surviving relaunch.
    static func makeAppDefaults(testing: Bool) -> UserDefaults {
        guard testing else { return .standard }
        let suite = "dmenu-mac.tests.appearance"
        UserDefaults().removePersistentDomain(forName: suite)
        return UserDefaults(suiteName: suite) ?? .standard
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = AppearanceManager.appDefaults) {
        self.defaults = defaults
    }

    // MARK: - Default Values
    // Internal (not private) so the tests can pin the defaults by identity.
    struct Defaults {
        static let searchTextColor = NSColor.textColor
        static let resultsTextColor = NSColor.textColor
        // Spotlight's selection tone: a neutral translucent glass card with light and dark
        // variants, not the warm system selection gray.
        static let selectionHighlightColor = NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return dark ? NSColor(white: 1, alpha: 0.19) : NSColor(white: 0, alpha: 0.07)
        }
        // Clear: the material provides the background, a chosen color tints it.
        static let windowBackgroundColor = NSColor.clear
        static let windowOpacity: CGFloat = 0.6
        static let fontName = "system"
        static let fontSize: CGFloat = 13.0
        static let windowPosition = WindowPosition.center
        static let screenSelection = ScreenSelection.activeWindow
        static let showIcons = false
        static let listLayout = ListLayout.vertical
    }

    // MARK: - Color Properties
    var searchTextColor: NSColor {
        get { colorForKey(UserDefaults.AppearanceKeys.searchTextColor) ?? Defaults.searchTextColor }
        set { setColor(newValue, forKey: UserDefaults.AppearanceKeys.searchTextColor) }
    }

    var resultsTextColor: NSColor {
        get { colorForKey(UserDefaults.AppearanceKeys.resultsTextColor) ?? Defaults.resultsTextColor }
        set { setColor(newValue, forKey: UserDefaults.AppearanceKeys.resultsTextColor) }
    }

    var selectionHighlightColor: NSColor {
        get {
            colorForKey(UserDefaults.AppearanceKeys.selectionHighlightColor) ??
                Defaults.selectionHighlightColor
        }
        set { setColor(newValue, forKey: UserDefaults.AppearanceKeys.selectionHighlightColor) }
    }

    var windowBackgroundColor: NSColor {
        get {
            colorForKey(UserDefaults.AppearanceKeys.windowBackgroundColor) ??
                Defaults.windowBackgroundColor
        }
        set { setColor(newValue, forKey: UserDefaults.AppearanceKeys.windowBackgroundColor) }
    }

    var windowOpacity: CGFloat {
        get {
            if defaults.object(forKey: UserDefaults.AppearanceKeys.windowOpacity) != nil {
                return CGFloat(defaults.double(forKey: UserDefaults.AppearanceKeys.windowOpacity))
            }
            return Defaults.windowOpacity
        }
        set { defaults.set(Double(newValue), forKey: UserDefaults.AppearanceKeys.windowOpacity) }
    }

    // MARK: - Font Properties
    var fontName: String {
        get { defaults.string(forKey: UserDefaults.AppearanceKeys.fontName) ?? Defaults.fontName }
        set { defaults.set(newValue, forKey: UserDefaults.AppearanceKeys.fontName) }
    }

    var fontSize: CGFloat {
        get {
            if defaults.object(forKey: UserDefaults.AppearanceKeys.fontSize) != nil {
                return CGFloat(defaults.double(forKey: UserDefaults.AppearanceKeys.fontSize))
            }
            return Defaults.fontSize
        }
        set { defaults.set(Double(newValue), forKey: UserDefaults.AppearanceKeys.fontSize) }
    }

    var currentFont: NSFont {
        if fontName == "system" {
            return NSFont.systemFont(ofSize: fontSize)
        } else {
            return NSFont(name: fontName, size: fontSize) ?? NSFont.systemFont(ofSize: fontSize)
        }
    }

    // MARK: - Layout Properties
    var windowPosition: WindowPosition {
        get {
            defaults.string(forKey: UserDefaults.AppearanceKeys.windowPosition)
                .flatMap(WindowPosition.init(rawValue:)) ?? Defaults.windowPosition
        }
        set { defaults.set(newValue.rawValue, forKey: UserDefaults.AppearanceKeys.windowPosition) }
    }

    var screenSelection: ScreenSelection {
        get {
            defaults.string(forKey: UserDefaults.AppearanceKeys.screenSelection)
                .flatMap(ScreenSelection.init(rawValue:)) ?? Defaults.screenSelection
        }
        set { defaults.set(newValue.rawValue, forKey: UserDefaults.AppearanceKeys.screenSelection) }
    }

    var showIcons: Bool {
        get { defaults.object(forKey: UserDefaults.AppearanceKeys.showIcons) as? Bool ?? Defaults.showIcons }
        set { defaults.set(newValue, forKey: UserDefaults.AppearanceKeys.showIcons) }
    }

    var listLayout: ListLayout {
        get {
            defaults.string(forKey: UserDefaults.AppearanceKeys.listLayout)
                .flatMap(ListLayout.init(rawValue:)) ?? Defaults.listLayout
        }
        set { defaults.set(newValue.rawValue, forKey: UserDefaults.AppearanceKeys.listLayout) }
    }

    // MARK: - Helper Methods
    private func colorForKey(_ key: String) -> NSColor? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data)
    }

    private func setColor(_ color: NSColor, forKey key: String) {
        if let data = try? NSKeyedArchiver.archivedData(
            withRootObject: color,
            requiringSecureCoding: false
        ) {
            defaults.set(data, forKey: key)
        }
    }

    func resetToDefaults() {
        searchTextColor = Defaults.searchTextColor
        resultsTextColor = Defaults.resultsTextColor
        // Dynamic colors do not survive UserDefaults: the archived form keeps only a
        // per-process name plus a static fallback, so after relaunch the dark variant
        // would be lost. Reset means "forget the choice": drop the key and let the
        // getter fall back to the dynamic default.
        defaults.removeObject(forKey: UserDefaults.AppearanceKeys.selectionHighlightColor)
        windowBackgroundColor = Defaults.windowBackgroundColor
        windowOpacity = Defaults.windowOpacity
        fontName = Defaults.fontName
        fontSize = Defaults.fontSize
        windowPosition = Defaults.windowPosition
        screenSelection = Defaults.screenSelection
        showIcons = Defaults.showIcons
        listLayout = Defaults.listLayout
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let appearanceSettingsChanged = Notification.Name("appearanceSettingsChanged")
}
