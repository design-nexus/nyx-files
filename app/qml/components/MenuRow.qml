// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import NyxFiles
import NyxFiles.System

// A row of a ContextMenu in the Files look, as legacy Files drew them: its icon (or room for one,
// so labels line up), the label, the key that does the same, a check or a submenu's arrow.
MenuItem {
    id: entry

    /// A symbolic theme icon.
    property string iconName
    /// The key that does the same, shown at the end ("Ctrl+C").
    property string shortcut
    /// It destroys something: drawn in the danger colour.
    property bool danger: false
    readonly property color ink: !enabled ? Theme.textDisabled : danger ? Theme.danger : Theme.text

    // A submenu with nothing to offer here (Open with for a folder) isn't shown, as legacy's wasn't.
    visible: subMenu === null || subMenu.enabled
    implicitWidth: Math.max(220, leftPadding + contentItem.implicitWidth + rightPadding)
    implicitHeight: visible ? Math.round(33 * Math.max(1, Theme.scale)) : 0
    height: visible ? implicitHeight : 0
    leftPadding: 10
    rightPadding: 10
    font.family: Theme.family
    font.pointSize: Theme.body

    indicator: Item {}
    arrow: Item {}
    contentItem: RowLayout {
        spacing: 10
        Item {
            implicitWidth: 16
            implicitHeight: 16
            Icon {
                anchors.centerIn: parent
                visible: !entry.checkable
                name: entry.iconName.length > 0 ? entry.iconName : entry.subMenu && entry.subMenu.iconName ? entry.subMenu.iconName : ""
                color: entry.danger && entry.enabled ? Theme.danger : entry.enabled ? Theme.textDim : Theme.textDisabled
            }
            Icon {
                anchors.centerIn: parent
                visible: entry.checkable && entry.checked
                name: "object-select-symbolic"
                path: "M3.5 8.5 6.5 11.5 12.5 4.5"
                color: Theme.accentText
            }
        }
        Text {
            Layout.fillWidth: true
            text: entry.text
            color: entry.ink
            font: entry.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        Text {
            visible: entry.shortcut.length > 0 && entry.subMenu === null
            text: entry.shortcut
            color: Theme.textMute
            font.family: Theme.family
            font.pointSize: Theme.body * 0.885
            Layout.leftMargin: 16
        }
        Icon {
            visible: entry.subMenu !== null
            Layout.leftMargin: 16
            name: "go-next-symbolic"
            path: "M3 8h10M9 4l4 4-4 4"
            size: 14
            color: Theme.textMute
        }
    }
    background: Rectangle {
        implicitHeight: 30
        radius: SystemTheme.radiusSmall
        color: !entry.highlighted || !entry.enabled ? "transparent"
             : entry.danger ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.14) : Theme.hover
    }
}
