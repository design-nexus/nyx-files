// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects

import NyxFiles
import NyxFiles.System

// A right-click menu in the Files look, as legacy Files' popover: its rows are MenuRows (with
// MenuIconStrip at the top and MenuRules between groups); a submenu's row is made one too.
Menu {
    id: menu

    /// Where `item` is among the menu's entries (the end when it isn't one).
    function indexOf(item) {
        for (let i = 0; i < count; ++i)
            if (itemAt(i) === item) return i
        return count
    }

    /// The icon its row takes as another menu's submenu.
    property string iconName

    // Drawn inside the window by Files: not as the desktop's native menu (Qt's default since 6.8),
    // nor as a window of its own, which the compositor may tile or decorate.
    // which would drop the strip, icons and keys.
    popupType: Popup.Item
    padding: 4
    overlap: 4
    // As wide as its widest row asks (Basic's Menu doesn't look).
    onAboutToShow: {
        let widest = 220
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i)
            if (item && item.visible) widest = Math.max(widest, item.implicitWidth)
        }
        width = widest + leftPadding + rightPadding
    }
    // Rows declared as plain MenuItems still read well.
    palette.windowText: Theme.text
    palette.text: Theme.text
    palette.buttonText: Theme.text
    palette.highlightedText: Theme.text
    palette.light: Theme.hover
    palette.midlight: Theme.hover
    palette.mid: Theme.panelEdge
    palette.dark: Theme.panelEdge
    palette.window: Theme.raised
    palette.base: Theme.raised
    font.family: Theme.family
    font.pointSize: Theme.body

    background: Item {
        implicitWidth: 220
        RectangularShadow {
            anchors.fill: card
            offset.y: 12
            blur: 32
            radius: card.radius
            color: Qt.rgba(0, 0, 0, Theme.light ? 0.18 : 0.55)
        }
        Rectangle {
            id: card
            anchors.fill: parent
            radius: SystemTheme.radiusDialog
            color: Theme.raised
            border.width: 1
            border.color: Theme.panelEdge
        }
    }
    delegate: MenuRow {}
}
