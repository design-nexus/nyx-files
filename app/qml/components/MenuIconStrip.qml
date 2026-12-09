// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import NyxFiles

// The row of icon buttons at the top of a ContextMenu (Cut, Copy, Rename, …), as legacy Files had:
// equal widths, the label and key as the tooltip, a separator under it.
// `buttons`: [{ icon, label, shortcut, danger, enabled, visible, run }].
MenuItem {
    id: strip

    property var buttons: []
    readonly property var shown: buttons.filter(button => button.visible === undefined || button.visible)

    hoverEnabled: false
    enabled: true
    implicitWidth: 220
    implicitHeight: visible ? 32 + 9 : 0
    height: implicitHeight
    padding: 0
    indicator: Item {}
    arrow: Item {}
    background: Item {}
    contentItem: ColumnLayout {
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            spacing: 2
            Repeater {
                model: strip.shown
                IconButton {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    iconName: modelData.icon
                    label: modelData.shortcut ? qsTr("%1 (%2)").arg(modelData.label).arg(modelData.shortcut) : modelData.label
                    Accessible.name: modelData.label
                    enabled: modelData.enabled === undefined || modelData.enabled
                    iconColor: !enabled ? Theme.textDisabled : modelData.danger ? Theme.danger : hovered ? Theme.text : Theme.textDim
                    onClicked: {
                        const run = modelData.run
                        strip.menu.dismiss()
                        run()
                    }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 2
            Layout.rightMargin: 2
            implicitHeight: 1
            color: Theme.panelEdge
        }
    }
}
