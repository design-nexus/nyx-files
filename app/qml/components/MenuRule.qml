// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic

import NyxFiles

// A ContextMenu's separator in the Files look.
MenuSeparator {
    topPadding: 4
    bottomPadding: 4
    leftPadding: 6
    rightPadding: 6
    implicitHeight: visible ? topPadding + bottomPadding + 1 : 0
    height: implicitHeight
    contentItem: Rectangle {
        implicitHeight: 1
        color: Theme.panelEdge
    }
}
