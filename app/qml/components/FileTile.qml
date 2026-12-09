// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts

import NyxFiles
import NyxFiles.System

// One entry in Icons view, as legacy Files drew it: its icon (or picture) on a framed card, a ring
// and a check when selected, then its name (dim, bold when selected) and a folder's item count.
Item {
    id: tile

    Accessible.role: Accessible.ListItem
    Accessible.name: loaded ? name : ""
    Accessible.description: isFolder ? qsTr("Folder") : ""
    Accessible.selectable: true
    Accessible.selected: selected

    required property int index
    required property string name
    required property bool isFolder
    required property bool loaded
    required property bool selected
    required property string thumbnail
    /// Its own colour and icon (path data, or `emoji:…`), from Customize; empty when none.
    required property string customColor
    required property string customIcon
    /// On the clipboard: 1 copied, 2 cut.
    required property int clipMark
    required property string iconName
    required property bool hidden
    required property string itemCountText
    readonly property color tint: customColor.length > 0 ? customColor : isFolder ? Theme.accent : Theme.folderIcon
    /// The frame's height; the icon is drawn at half of it, as legacy's was.
    property int iconSize: 64
    readonly property int frameHeight: iconSize + 48
    readonly property int glyph: Math.round(frameHeight / 2)

    property bool editing: false

    signal activated()
    signal renameAccepted(string name)
    signal renameCancelled()
    signal clicked(int modifiers)

    HoverHandler { id: hover }
    TapHandler {
        id: tap
        onTapped: tile.clicked(tap.point.modifiers)
        onDoubleTapped: tile.activated()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 6
        Rectangle {
            id: frame
            Layout.fillWidth: true
            Layout.preferredHeight: tile.frameHeight
            radius: SystemTheme.radiusCard
            color: Theme.field
            border.width: tile.selected ? 2 : hover.hovered ? 1 : 0
            border.color: tile.selected ? Theme.accent : Theme.panelEdge
            clip: true
            Image {
                id: picture
                anchors.fill: parent
                anchors.margins: tile.selected ? 2 : 0
                // An icon given in Customize shows in its place.
                visible: status === Image.Ready && tile.customIcon.length === 0
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(320, 240)
                source: tile.thumbnail.length > 0 && AppSettings.showThumbnails ? "image://thumbnail/" + tile.thumbnail : ""
            }
            Icon {
                visible: !picture.visible && !tile.customIcon.startsWith("emoji:")
                anchors.centerIn: parent
                opacity: tile.hidden ? 0.6 : 1
                size: tile.glyph
                name: tile.customIcon.length > 0 || !tile.loaded ? "" : tile.iconName
                colored: true
                strokeWidth: 0.9
                color: tile.tint
                fill: tile.isFolder && tile.customIcon.length === 0 ? Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, 0.18) : "transparent"
                path: tile.customIcon.length > 0 ? tile.customIcon
                    : tile.isFolder ? "M1.5 4.2c0-.7.5-1.2 1.2-1.2h3.4l1.5 1.5h5.7c.7 0 1.2.5 1.2 1.2v6.6c0 .7-.5 1.2-1.2 1.2H2.7c-.7 0-1.2-.5-1.2-1.2z"
                                    : "M4 2h5l3 3v9H4zM9 2v3h3"
            }
            Text {
                visible: !picture.visible && tile.customIcon.startsWith("emoji:")
                anchors.centerIn: parent
                text: tile.customIcon.substring(6)
                font.pixelSize: tile.glyph * 0.8
            }
            // Selected: a check in the corner.
            Rectangle {
                visible: tile.selected
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 8
                width: 20; height: 20; radius: 10
                color: Theme.accent
                Icon { anchors.centerIn: parent; size: 12; name: "object-select-symbolic"; path: "M3.5 8.5 6.5 11.5 12.5 4.5"; color: Theme.accentInk; strokeWidth: 2 }
            }
            ClipBadge {
                mark: tile.clipMark
                edge: Math.max(14, tile.glyph / 4)
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
            }
        }
        NameEditor {
            visible: tile.editing
            Layout.fillWidth: true
            original: tile.name
            isFolder: tile.isFolder
            horizontalAlignment: TextInput.AlignHCenter
            onVisibleChanged: if (visible) begin()
            onCommitted: (name) => tile.renameAccepted(name)
            onCancelled: tile.renameCancelled()
        }
        Text {
            visible: !tile.editing
            Layout.fillWidth: true
            // 10xer's find marks what matched.
            readonly property string found: AppSettings.tenxer && tile.Window.window && tile.Window.window.tenxer ? tile.Window.window.tenxer.found : ""
            textFormat: found.length > 0 ? Text.StyledText : Text.PlainText
            text: !tile.loaded ? "" : found.length > 0 ? Theme.marked(tile.name, found) : tile.name
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            color: tile.selected ? Theme.text : Theme.textSoft
            font.family: Theme.family
            font.pointSize: Theme.small
            font.weight: tile.selected ? Font.DemiBold : Font.Normal
        }
        Text {
            visible: !tile.editing && tile.itemCountText.length > 0
            Layout.fillWidth: true
            Layout.topMargin: -4
            text: tile.itemCountText
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: Theme.textMute
            font.family: Theme.family
            font.pointSize: Theme.small * 0.92
        }
        Item { Layout.fillHeight: true }
    }
}
