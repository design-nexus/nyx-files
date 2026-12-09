// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import NyxFiles

// A labelled button on the field surface, with an optional leading icon and menu chevron, as
// the New button is.
AbstractButton {
    id: button

    property string iconPath
    property string iconName
    property bool menu: false
    /// It destroys something: legacy's danger-text look.
    property bool danger: false

    implicitHeight: Theme.controlSize
    implicitWidth: row.implicitWidth + 20
    focusPolicy: Qt.TabFocus
    Accessible.name: text

    background: Rectangle {
        radius: Theme.radius
        color: button.danger ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, button.hovered ? 0.18 : 0.1)
             : button.down ? Theme.control : button.hovered ? Theme.mix(Theme.field, Theme.text, 0.06) : Theme.field
        border.width: button.visualFocus ? 1 : 0
        border.color: Theme.selectionEdge
    }
    contentItem: Item {
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Icon { visible: button.iconPath.length > 0 || button.iconName.length > 0; path: button.iconPath; name: button.iconName; color: Theme.text; size: 15 }
            Text {
                text: button.text
                color: button.danger ? Theme.danger : Theme.text
                font.family: Theme.family
                font.pointSize: Theme.body
            }
            Icon { visible: button.menu; path: "m4 6 4 4 4-4"; color: Theme.textMute; size: 11; strokeWidth: 1.8 }
        }
    }
}
