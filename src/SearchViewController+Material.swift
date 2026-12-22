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

import Cocoa

extension SearchViewController {
    // MARK: - Material

    /// Corner radius of the floating panel; continuous (squircle) like system windows.
    static let panelCornerRadius: CGFloat = 12

    /// Cap on the background tint's effective alpha: the chosen color stays a light wash on
    /// top of the blur, so the blur, border and shadow survive any settings combination,
    /// opacity slider included.
    static let tintAlphaCap: CGFloat = 0.3

    /// Installs the blurred material container behind the content once, then refreshes the
    /// background tint and the edge decoration for the effective position: rounded corners,
    /// hairline border and shadow only in center mode, so the full-width bar stays square.
    func updateMaterial() {
        guard isViewLoaded, let window = view.window else { return }
        let material: NSVisualEffectView
        if let installed = materialView {
            material = installed
        } else {
            material = NSVisualEffectView(frame: view.bounds)
            material.autoresizingMask = [.width, .height]
            material.material = .popover
            material.blendingMode = .behindWindow
            // The panel never activates normally, and an inactive material dims without this.
            material.state = .active
            material.wantsLayer = true
            view.addSubview(material, positioned: .below, relativeTo: nil)
            let tint = NSView(frame: material.bounds)
            tint.autoresizingMask = [.width, .height]
            tint.wantsLayer = true
            material.addSubview(tint)
            materialView = material
            tintView = tint
        }

        let centered = windowPosition == .center
        let radius = centered ? Self.panelCornerRadius : 0
        window.hasShadow = centered

        let layer = material.layer
        layer?.cornerRadius = radius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = centered
        // Clip the content to the same silhouette, so a highlight at x = 0 (horizontal mode)
        // cannot overhang the corner cutouts.
        view.layer?.cornerRadius = radius
        view.layer?.masksToBounds = centered

        // The border lives on the tint layer so it draws over the tint (a layer paints its
        // background color before its border), instead of under it.
        // withAlphaComponent replaces the alpha, so scale by the color's own: clear stays clear.
        let base = appearanceManager.windowBackgroundColor
        let backgroundColor = base.withAlphaComponent(min(base.alphaComponent
            * appearanceManager.windowOpacity, Self.tintAlphaCap))
        let tintLayer = tintView?.layer
        tintLayer?.backgroundColor = backgroundColor.cgColor
        tintLayer?.cornerRadius = radius
        tintLayer?.cornerCurve = .continuous
        tintLayer?.borderWidth = centered ? 1 : 0
        tintLayer?.borderColor = NSColor.separatorColor.cgColor
    }
}
