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

import Carbon
import Cocoa

class InputField: NSTextField {
    /// Moves the selection to the next/previous result for ctrl+j/k/n/p; the view
    /// controller installs it in vertical layout only. Without it the keys keep
    /// their editing meaning.
    var onMoveSelection: ((Bool) -> Void)?

    override func becomeFirstResponder() -> Bool {
        let responderStatus =  super.becomeFirstResponder()

        if let fieldEditor = self.window?.fieldEditor(true, for: self) as? NSTextView {
            fieldEditor.selectedTextAttributes = [
                NSAttributedString.Key.backgroundColor: AppearanceManager.shared.selectionHighlightColor
            ]
            // Make blinking cursos transparent
            fieldEditor.insertionPointColor = NSColor.clear
        }

        return responderStatus
    }

    // The app has no Edit menu, so standard editing shortcuts must be routed manually.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if handleNavigationKey(event) { return true }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let action: Selector?

        switch (modifiers, event.charactersIgnoringModifiers) {
        case (.command, "v"): action = #selector(NSText.paste(_:))
        case (.command, "c"): action = #selector(NSText.copy(_:))
        case (.command, "x"): action = #selector(NSText.cut(_:))
        case (.command, "a"): action = #selector(NSText.selectAll(_:))
        case (.command, "z"): action = Selector(("undo:"))
        case ([.command, .shift], "z"), ([.command, .shift], "Z"): action = Selector(("redo:"))
        default: action = nil
        }

        if let action = action, currentEditor() != nil,
           NSApp.sendAction(action, to: nil, from: self) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// dmenu-style navigation: ctrl+j/n down, ctrl+k/p up, matched by physical key code so
    /// it works on any keyboard layout. Consumes the key only when a handler is installed.
    private func handleNavigationKey(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .control,
              let move = onMoveSelection else { return false }
        switch event.keyCode {
        case UInt16(kVK_ANSI_J), UInt16(kVK_ANSI_N):
            move(true)
            return true
        case UInt16(kVK_ANSI_K), UInt16(kVK_ANSI_P):
            move(false)
            return true
        default:
            return false
        }
    }
}
