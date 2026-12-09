// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic

import NyxFiles

// A ContextMenu's separator: a gap between groups, as legacy's menus had (no line).
MenuSeparator {
    padding: 0
    implicitHeight: visible ? 10 : 0
    height: implicitHeight
    contentItem: Item {}
}
