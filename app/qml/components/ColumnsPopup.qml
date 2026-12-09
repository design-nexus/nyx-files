// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic

import NyxFiles
import NyxFiles.System

// The List columns shown, as legacy's popover: a heading, a check row per column, which leaves it
// open while columns are switched, and a reset that closes it. A right click on the headings, or
// Columns in empty space's menu, opens it where the pointer is.
ContextMenu {
    id: popup

    // Opened where the pointer is (the right click, or the menu row it came from), as legacy's.
    function openHere() { popup.popup() }
    // Switching a column keeps it open where it was, as legacy's popover stayed.
    function reopen() {
        const at = Qt.point(popup.x, popup.y)
        Qt.callLater(() => popup.popup(at.x, at.y))
    }

    MenuItem {
        enabled: false
        implicitHeight: 28
        background: Item {}
        contentItem: Text {
            leftPadding: 4
            text: qsTr("Columns")
            color: Theme.textMute
            font.family: Theme.family
            font.pointSize: Theme.body * 0.846
            font.weight: Font.DemiBold
            verticalAlignment: Text.AlignVCenter
        }
    }
    ColumnRow { key: "mode"; text: qsTr("Mode") }
    ColumnRow { key: "size"; text: qsTr("Size") }
    ColumnRow { key: "kind"; text: qsTr("Kind") }
    ColumnRow { key: "modified"; text: qsTr("Modified") }
    MenuRule {}
    MenuRow {
        text: qsTr("Reset to default columns")
        onTriggered: AppSettings.resetListColumns()
    }

    // A column's row: a check where it's shown, as legacy's popover drew it.
    component ColumnRow: MenuRow {
        property string key
        readonly property bool shown: AppSettings.listColumns.some(column => column.key === key && column.shown !== false)
        objectName: "column:" + key
        iconName: shown ? "object-select-symbolic" : ""
        onTriggered: {
            AppSettings.listColumns = AppSettings.listColumns.map(column => column.key !== key ? column
                : Object.assign({}, column, { shown: column.shown === false }))
            popup.reopen()
        }
    }
}
