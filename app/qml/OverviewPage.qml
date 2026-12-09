// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import NyxFiles
import NyxFiles.System

// The Overview, laid out as legacy Files' was: one column of sections, each a heading and a grid
// of cards. Files used lately (with thumbnails), pinned folders and favorites, every drive with how
// full it is, what is new in Downloads, then a line for the Trash.
Flickable {
    id: page

    required property var browser
    required property var places
    required property var recent
    required property var favorites
    required property var trash
    required property var downloads
    readonly property string status: ""
    readonly property string currentPath: ""
    readonly property bool narrow: width < 760
    /// A file was clicked: the window opens it.
    signal fileActivated(string path)
    /// A right click on an item: the window shows what can be done with it.
    signal menuRequested(string path, bool isFolder)
    /// Empty Trash was clicked: the window asks first.
    signal emptyTrashRequested()

    function activate(path, isFolder) {
        if (isFolder) browser.goPath(path)
        else fileActivated(path)
    }
    function step(delta) {}

    function focusList() { forceActiveFocus() }

    contentHeight: column.implicitHeight + 38
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    // A section's heading, with a link at its end.
    component Head: RowLayout {
        id: head
        property string title
        property string link
        signal linkClicked()
        Layout.fillWidth: true
        Layout.topMargin: 22
        Layout.bottomMargin: 10
        Layout.preferredHeight: 24
        Text {
            text: head.title
            color: Theme.text
            font.family: Theme.family
            font.pointSize: Theme.body * 1.077
            font.weight: Font.DemiBold
        }
        Item { Layout.fillWidth: true }
        AbstractButton {
            visible: head.link.length > 0
            implicitHeight: 24
            implicitWidth: linkText.implicitWidth + 12
            onClicked: head.linkClicked()
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: Rectangle { radius: Theme.radius; color: parent.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.1) : "transparent" }
            contentItem: Text {
                id: linkText
                text: head.link
                color: Theme.accentText
                font.family: Theme.family
                font.pointSize: Theme.body * 0.923
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // A card: legacy's overview-card (the card colour, a hairline, the card radius).
    component Card: AbstractButton {
        id: card
        /// The grid it's in.
        property var grid: null
        property string path
        property bool isFolder: true
        /// A right click shows its menu (a drive's card has none, as legacy's).
        property bool hasMenu: true
        default property alias content: inside.data
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        hoverEnabled: true
        padding: 0
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: if (card.hasMenu && card.path.length > 0) page.menuRequested(card.path, card.isFolder)
        }
        background: Rectangle {
            radius: SystemTheme.radiusCard
            color: card.hovered ? Theme.mix(Theme.raised, Theme.text, 0.04) : Theme.raised
            border.width: 1
            border.color: Theme.panelEdge
        }
        contentItem: Item {
            id: inside
            implicitHeight: childrenRect.height
            clip: true
        }
    }

    component Name: Text {
        Layout.fillWidth: true
        elide: Text.ElideMiddle
        color: Theme.text
        font.family: Theme.family
        font.pointSize: Theme.body
        font.weight: Font.Medium
    }
    component Detail: Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        color: Theme.textMute
        font.family: Theme.family
        font.pointSize: Theme.body * 0.846
    }

    ColumnLayout {
        id: column
        x: page.narrow ? 10 : 20
        y: page.narrow ? 10 : 14
        width: page.width - 2 * x
        spacing: 0

        // Recent: cards with the file's picture, or its icon on a field.
        Head {
            visible: page.recent.count > 0
            Layout.topMargin: 0
            title: qsTr("Recent")
            link: qsTr("Show all")
            onLinkClicked: page.browser.goPage(2)
        }
        GridLayout {
            id: recentGrid
            // The cards shown, counted from its Repeaters (not its children, which the fillers change).
            property list<Repeater> sources: [recentCards]
            readonly property int cards: {
                let n = 0
                for (const source of sources)
                    for (let i = 0; i < source.count; ++i)
                        if (source.itemAt(i) && source.itemAt(i).visible) ++n
                return n
            }
            visible: page.recent.count > 0
            Layout.fillWidth: true
            columns: page.narrow ? 4 : 5
            columnSpacing: 12
            rowSpacing: 12
                        Repeater {
                id: recentCards
                model: page.recent
                delegate: Card {
                    id: recentCard
                    grid: recentGrid
                    required property int index
                    required property string name
                    required property bool isFolder
                    required property string whenText
                    required property string thumbnail
                    required property string iconName
                    visible: index < (page.narrow ? 4 : 5)
                    path: page.recent.pathAt(index)
                    onClicked: page.activate(path, isFolder)
                    ColumnLayout {
                        width: recentCard.width
                        spacing: 0
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 116
                            color: Theme.field
                            Image {
                                id: recentPicture
                                anchors.fill: parent
                                visible: status === Image.Ready
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(340, 232)
                                source: recentCard.thumbnail.length > 0 && AppSettings.showThumbnails ? "image://thumbnail/" + recentCard.thumbnail : ""
                            }
                            Icon {
                                anchors.centerIn: parent
                                visible: !recentPicture.visible
                                size: 40
                                name: recentCard.iconName
                                colored: true
                                path: "M4 2h5l3 3v9H4zM9 2v3h3"
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.margins: 12
                            Layout.topMargin: 9
                            Layout.bottomMargin: 11
                            spacing: 2
                            Name { text: recentCard.name }
                            Detail { text: recentCard.whenText }
                        }
                    }
                }
            }
            // Empty cells, so a short row's cards stay one column wide.
            Repeater {
                model: Math.max(0, recentGrid.columns - recentGrid.cards)
                Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
            }
        }

        // Pinned folders, then favorites.
        Head { title: qsTr("Pinned") }
        GridLayout {
            id: pins
            // The cards shown, counted from its Repeaters (not its children, which the fillers change).
            property list<Repeater> sources: [pinCards, favoriteCards]
            readonly property int cards: {
                let n = 0
                for (const source of sources)
                    for (let i = 0; i < source.count; ++i)
                        if (source.itemAt(i) && source.itemAt(i).visible) ++n
                return n
            }
            visible: cards > 0
            Layout.fillWidth: true
            columns: page.narrow ? 2 : 4
            columnSpacing: 12
            rowSpacing: 12
                        Repeater {
                id: pinCards
                model: page.places
                delegate: Card {
                    id: pinCard
                    grid: pins
                    required property var model
                    visible: model.section === 2
                    path: model.path
                    onClicked: page.browser.goPath(model.path)
                    PinBody { width: pinCard.width; icon: pinCard.model.themeIcon; title: pinCard.model.name; detail: pinCard.model.path }
                }
            }
            Repeater {
                id: favoriteCards
                model: page.favorites
                delegate: Card {
                    id: favoriteCard
                    grid: pins
                    required property var model
                    path: model.path
                    isFolder: model.isFolder
                    onClicked: page.activate(model.path, model.isFolder)
                    PinBody { width: favoriteCard.width; icon: "starred-symbolic"; title: favoriteCard.model.name; detail: favoriteCard.model.folder }
                }
            }
            // Empty cells, so a short row's cards stay one column wide.
            Repeater {
                model: Math.max(0, pins.columns - pins.cards)
                Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
            }
        }
        // Nothing pinned or starred yet: what to do about it.
        ColumnLayout {
            visible: pins.cards === 0
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 4
            Icon { Layout.alignment: Qt.AlignHCenter; name: "starred-symbolic"; path: "M8 2l1.8 3.7 4 .6-2.9 2.8.7 4L8 11.2 4.4 13.1l.7-4L2.2 6.3l4-.6z"; color: Theme.textMute; size: 24 }
            Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Nothing pinned yet"); color: Theme.text; font.family: Theme.family; font.pointSize: Theme.body * 1.154; font.weight: Font.DemiBold }
            Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Pin folders to the sidebar or star files and folders to keep them here"); color: Theme.textDim; font.family: Theme.family; font.pointSize: Theme.body }
        }

        // Every drive: its name, how full it is, what is free.
        Head { title: qsTr("Storage") }
        GridLayout {
            id: storageGrid
            // The cards shown, counted from its Repeaters (not its children, which the fillers change).
            property list<Repeater> sources: [storageCards]
            readonly property int cards: {
                let n = 0
                for (const source of sources)
                    for (let i = 0; i < source.count; ++i)
                        if (source.itemAt(i) && source.itemAt(i).visible) ++n
                return n
            }
            Layout.fillWidth: true
            columns: page.narrow ? 1 : 3
            columnSpacing: 12
            rowSpacing: 12
                        Repeater {
                id: storageCards
                model: page.places
                delegate: Card {
                    id: storageCard
                    grid: storageGrid
                    hasMenu: false
                    required property var model
                    visible: model.section === 3 && model.page === 0
                    path: model.path
                    onClicked: if (model.path.length > 0) page.browser.goPath(model.path)
                    ColumnLayout {
                        x: 14
                        width: storageCard.width - 28
                        spacing: 8
                        Item { Layout.preferredHeight: 4 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            spacing: 8
                            Icon { name: storageCard.model.themeIcon; path: storageCard.model.icon; color: Theme.textDim }
                            Name { text: storageCard.model.name; elide: Text.ElideRight }
                        }
                        Rectangle {
                            visible: storageCard.model.used >= 0
                            Layout.fillWidth: true
                            implicitHeight: 6
                            radius: 3
                            color: Theme.field
                            Rectangle {
                                width: parent.width * Math.max(0, storageCard.model.used)
                                height: parent.height
                                radius: 3
                                color: storageCard.model.used > 0.9 ? Theme.danger : Theme.accent
                            }
                        }
                        Detail { text: storageCard.model.freeText; font.pointSize: Theme.body * 0.923 }
                        Item { Layout.preferredHeight: 4 }
                    }
                }
            }
            // Empty cells, so a short row's cards stay one column wide.
            Repeater {
                model: Math.max(0, storageGrid.columns - storageGrid.cards)
                Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
            }
        }

        // New in Downloads: rows in two columns.
        Head {
            visible: downloadCards.count > 0
            title: qsTr("New in Downloads")
            link: qsTr("Open")
            onLinkClicked: page.browser.goPath(page.downloads.folder)
        }
        GridLayout {
            id: downloadsGrid
            // The cards shown, counted from its Repeaters (not its children, which the fillers change).
            property list<Repeater> sources: [downloadCards]
            readonly property int cards: {
                let n = 0
                for (const source of sources)
                    for (let i = 0; i < source.count; ++i)
                        if (source.itemAt(i) && source.itemAt(i).visible) ++n
                return n
            }
            visible: downloadCards.count > 0
            Layout.fillWidth: true
            columns: page.narrow ? 1 : 2
            columnSpacing: 12
            rowSpacing: 12
                        Repeater {
                id: downloadCards
                model: page.downloads
                delegate: Card {
                    id: downloadCard
                    grid: downloadsGrid
                    required property int index
                    required property string name
                    required property bool isFolder
                    required property bool loaded
                    required property string sizeText
                    required property string modifiedText
                    required property string iconName
                    visible: index < 6
                    path: page.downloads.pathAt(index)
                    isFolder: downloadCard.isFolder
                    onClicked: page.activate(path, isFolder)
                    RowLayout {
                        x: 12
                        width: downloadCard.width - 24
                        height: 44
                        spacing: 12
                        Icon { size: 18; name: downloadCard.loaded ? downloadCard.iconName : ""; colored: true; path: "M4 2h5l3 3v9H4zM9 2v3h3" }
                        Name { text: downloadCard.name }
                        Detail {
                            Layout.fillWidth: false
                            text: [downloadCard.sizeText, downloadCard.modifiedText].filter(part => part.length > 0).join(" · ")
                        }
                    }
                }
            }
            // Empty cells, so a short row's cards stay one column wide.
            Repeater {
                model: Math.max(0, downloadsGrid.columns - downloadsGrid.cards)
                Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
            }
        }

        // The Trash, a line: what it holds, Open, Empty.
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 16
            implicitHeight: 46
            radius: SystemTheme.radiusCard
            color: "transparent"
            border.width: 1
            border.color: Theme.panelEdge
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 8
                spacing: 8
                Icon { name: page.trash.count > 0 ? "user-trash-full-symbolic" : "user-trash-symbolic"; path: "M3 4.5h10M6 4.5V3h4v1.5M4.5 4.5l.7 9h5.6l.7-9"; color: Theme.textDim }
                Text {
                    Layout.fillWidth: true
                    textFormat: Text.StyledText
                    text: page.trash.count === 0 ? qsTr("The Trash is empty")
                        : qsTr("Trash holds <b>%1</b>").arg(qsTr("%n items", "", page.trash.count))
                    color: Theme.textDim
                    font.family: Theme.family
                    font.pointSize: Theme.body
                }
                Button { text: qsTr("Open"); onClicked: page.browser.goPage(4) }
                Button {
                    visible: page.trash.count > 0
                    text: qsTr("Empty…")
                    danger: true
                    onClicked: page.emptyTrashRequested()
                }
            }
        }
    }

    // A pin's card: its icon, its name, where it is.
    component PinBody: RowLayout {
        id: pinBody
        property string icon
        property string title
        property string detail
        height: 64
        spacing: 12
        Item { implicitWidth: 4 }
        Icon { name: pinBody.icon; path: "M2 4.5h4l1.5 1.5H14v6.5H2z"; color: Theme.textDim; size: 20 }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 16
            spacing: 2
            Name { text: pinBody.title; font.weight: Font.DemiBold }
            Detail { text: pinBody.detail; font.pointSize: Theme.body * 0.923; elide: Text.ElideMiddle }
        }
    }
}
