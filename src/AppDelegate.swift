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
import Carbon
import Settings
import KeyboardShortcuts

extension Settings.PaneIdentifier {
    static let general = Self("general")
    static let appearance = Self("appearance")
    static let shortcuts = Self("shortcuts")
    static let aliases = Self("aliases")
}

// import legacy settings if they existed
let kLegacyKc = "kDefaultsGlobalShortcutKeycode"
let kLegacyMf = "kDefaultsGlobalShortcutModifiedFlags"

extension KeyboardShortcuts.Name {
    static let activateSearch = Self("activateSearchGlobalShortcut", initial: .init(
        (UserDefaults.standard.object(forKey: kLegacyKc) != nil) ?
            KeyboardShortcuts.Key(rawValue: UserDefaults.standard.integer(forKey: kLegacyKc)):
                .space,
        modifiers: (UserDefaults.standard.object(forKey: kLegacyKc) != nil) ?
        NSEvent.ModifierFlags(rawValue: UInt(UserDefaults.standard.integer(forKey: kLegacyMf))) :
            [.command]))
}

@main
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    @IBOutlet var controllerWindow: NSWindowController?

    private(set) var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        // First: it tells upgrades from new installs by keys the hotkey setup writes.
        showOnboardingIfNeeded()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "text.magnifyingglass", accessibilityDescription: "dmenu-mac")
            button.image?.isTemplate = true
        }
        setupMenus()
        setupKeyboardShortcut()
    }

    func applicationWillTerminate(_ aNotification: Notification) {
    }

    // Opening the app again (Finder, Launchpad, Spotlight) shows the launcher, so it stays
    // reachable even when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // While Setup or Settings is open the Dock icon brings that window back instead.
        if DockPresence.shared.reopen() {
            return false
        }
        resumeApp()
        return false
    }

    private func setupKeyboardShortcut() {
        // KeyboardShortcuts 3.x APIs are main-actor isolated; AppKit calls this on the main thread.
        MainActor.assumeIsolated {
            KeyboardShortcuts.onKeyUp(for: .activateSearch) { [weak self] in
                self?.resumeApp()
            }
        }
    }

    func setupMenus() {
        let menu = NSMenu()

        let open = NSMenuItem(title: "Open", action: #selector(resumeApp), keyEquivalent: "")
        menu.addItem(open)

        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(settings)

        menu.addItem(NSMenuItem(title: "Run Setup Again…", action: #selector(runSetup), keyEquivalent: ""))

        menu.addItem(NSMenuItem.separator())

        menu.addItem(NSMenuItem(title: "Quit dmenu-mac",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    /// Reused on every hotkey press; a new controller would re-read stdin and rescan the app folders.
    var searchViewController: SearchViewController? {
        NSApp.windows.lazy.compactMap { $0.contentViewController as? SearchViewController }.first
    }

    @objc func resumeApp() {
        searchViewController?.resumeApp()
    }

    @objc func openSettings() {
        // show() only activates the app, which macOS 14+ may refuse for an accessory app, so
        // DockPresence makes it a regular app and orders the window front. It goes first so it
        // remembers the app to return focus to.
        if let window = settingsWindowController.window {
            DockPresence.shared.show(window)
        }
        settingsWindowController.show()
    }

    private lazy var settings: [SettingsPane] = [
        GeneralSettingsView.pane(),
        AppearanceSettingsView.pane(),
        SearchShortcutsSettingsView.pane(),
        AliasSettingsView.pane()
    ]

    private lazy var settingsWindowController: SettingsWindowController = {
        let controller = SettingsWindowController(
            panes: settings,
            style: .toolbarItems,
            animated: true,
            hidesToolbarForSingleItem: false
        )

        if let window = controller.window {
            window.styleMask.remove(.resizable)
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            // The package asks for the .preference toolbar (title in its own row above the
            // pane buttons, the macOS 11 settings look); the current native chrome is a
            // single unified row. The traffic-light buttons stay visible too: a settings
            // window with one lone close button reads as a utility window, not native.
            // The inline title is hidden because four labeled pane buttons plus a title do
            // not fit the row (they overflow into a >> chevron); the selected toolbar item
            // already shows the pane name, the same trade the package's segmented style makes.
            window.toolbarStyle = .unified
            window.titleVisibility = .hidden
        }

        return controller
    }()
}
