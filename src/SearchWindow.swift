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

/// Takes keyboard input without activating the app, so the previous app stays frontmost.
class SearchWindow: NSPanel {

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask,
                  backing backingStoreType: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style.union(.nonactivatingPanel),
                   backing: backingStoreType, defer: flag)
    }

    override func awakeFromNib() {
        // updateMaterial owns hasShadow per position; the panel only gets a shadow in center.
        self.hasShadow = false
        self.hidesOnDeactivate = false
        self.collectionBehavior = NSWindow.CollectionBehavior.canJoinAllSpaces
        // Stay above a side Dock, which the full-width top/bottom bar overlaps, but below
        // the menu bar. The window sits between the menu bar and a bottom Dock (see barArea).
        self.level = NSWindow.Level(rawValue: NSWindow.Level.dock.rawValue + 1)
        updatePosition()
    }

    /**
     * Updates search window position. `monitor` is a screen index that overrides `screen` when valid.
     */
    func updatePosition(_ position: WindowPosition = AppearanceManager.shared.windowPosition,
                        screen selection: ScreenSelection = AppearanceManager.shared.screenSelection,
                        monitor: Int? = nil) {
        guard let screen = ScreenPicker.pick(from: NSScreen.screens, selection: selection, monitor: monitor,
                                             context: .current(), fallback: NSScreen.main) else { return }

        let frame = Self.frame(for: position, in: Self.barArea(of: screen), height: self.frame.height)
        setFrame(frame, display: false)
    }

    /**
     * The screen's full width, between the menu bar and a bottom Dock. A centered window is
     * centered within this area. A Dock on the side doesn't narrow the area, since the
     * window level keeps the window above it.
     */
    static func barArea(of screen: ScreenDescribing) -> NSRect {
        let visible = screen.visibleFrame
        return NSRect(x: screen.frame.minX, y: visible.minY, width: screen.frame.width, height: visible.height)
    }

    /// Fraction of the screen width a centered window takes; bump to 0.25 for a narrower look.
    private static let centerWidthFraction: CGFloat = 1.0 / 3.0

    /**
     * Frame of the given height within `screenFrame`: a full-width bar pinned to the top or
     * bottom edge, or for `.center` a window ~1/3 of the screen width, centered.
     */
    static func frame(for position: WindowPosition, in screenFrame: NSRect, height: CGFloat) -> NSRect {
        switch position {
        case .top:
            return NSRect(x: screenFrame.minX, y: screenFrame.maxY - height,
                          width: screenFrame.width, height: height)
        case .bottom:
            return NSRect(x: screenFrame.minX, y: screenFrame.minY,
                          width: screenFrame.width, height: height)
        case .center:
            let width = screenFrame.width * centerWidthFraction
            return NSRect(x: screenFrame.midX - width / 2, y: screenFrame.midY - height / 2,
                          width: width, height: height)
        }
    }

    // The app has no main menu (LSUIElement), so handle Cmd-, here to open Settings.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "," {
            return NSApp.sendAction(#selector(AppDelegate.openSettings), to: nil, from: self)
        }
        return super.performKeyEquivalent(with: event)
    }

    // Replaces hidesOnDeactivate, since the app never activates.
    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return false
    }
}
