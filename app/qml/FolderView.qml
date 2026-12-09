// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import NyxFiles
import NyxFiles.System

// A folder, in the view the tab has chosen for it: List (columns you can sort by), Icons,
// Columns, Compact List or Gallery (Dual Pane is two of these). Clicks select (Ctrl adds or
// removes, Shift extends), a box dragged from empty space selects what it covers, and a double
// click or Enter opens a folder. A focus scope: in Dual Pane each pane keeps its own focus.
FocusScope {
    id: view

    required property var browser
    required property var transfers
    required property var ops
    /// A right click: on `row` (selected now if it was not), or on empty space (-1).
    signal contextRequested(int row)
    readonly property var folderModel: browser ? browser.folderModel : null
    /// The view: the tab's, or one a Dual Pane pane is held to (-1: the tab's).
    property int forcedMode: -1
    readonly property int mode: forcedMode >= 0 ? forcedMode : browser ? browser.view : 0
    /// The window's preview, which Gallery shows large.
    property var preview: null
    /// The list the keyboard and selection go by in this view.
    readonly property var current: mode === 1 ? grid : mode === 3 ? compact : mode === 4 ? strip : list
    readonly property int selectionCount: folderModel ? folderModel.selectionCount : 0
    readonly property string status: {
        const items = qsTr("%n items", "", list.count)
        return selectionCount > 0 ? items + " · " + qsTr("%n selected", "", selectionCount) : items
    }
    // The item the keyboard is on, for the preview; read again as the folder or selection changes.
    readonly property string currentPath: folderModel ? (folderModel.generation, folderModel.selectionCount,
        folderModel.pathAt(current.currentIndex)) : ""
    // Moves to the next or previous item (`delta` rows), as the preview's arrows do.
    function step(delta) {
        if (current.count > 0) moveBy(current, delta, 0)
    }

    // The row whose name is being edited, or -1.
    property int renamingRow: -1
    signal notice(string message)
    /// A file was double-clicked or Entered: the window opens it.
    signal fileActivated(string path)
    /// A drop was taken: what it did (Transfers.Dropped), into `target`.
    signal dropped(int result, string target)
    /// A right click on an item in a column other than the current folder's.
    signal pathMenuRequested(string path, bool isFolder)
    /// A right click on List's headings: the columns shown, at `x`, `y` in the window.
    signal columnsRequested(real x, real y)
    /// Icons view's selection bar asked for `what` (copy, move, compress, trash) on the selection.
    signal selectionAction(string what)

    function startRename() {
        if (folderModel.selectionCount === 1 && current.currentIndex >= 0 && folderModel.isSelected(current.currentIndex))
            renamingRow = current.currentIndex
    }
    // Starts a drag of the selection (or `row`) from `item`, carrying file URIs.
    function startDrag(item, row) {
        item.Drag.mimeData = { "text/uri-list": transfers.dragUris(folderModel, row) }
        item.Drag.active = true
    }
    function finishRename(name) {
        const row = renamingRow
        renamingRow = -1
        if (name.length > 0) folderModel.rename(row, name)
        focusList()
    }
    Connections {
        target: view.folderModel
        function onFailed(message) { view.notice(message) }
        function onFolderChanged() { view.renamingRow = -1; view.pendingRename = "" }
    }
    // A new folder or file is renamed as soon as it shows up.
    property string pendingRename
    Connections {
        target: view.ops
        function onCreated(folder, name) {
            if (folder === view.folderModel) {
                view.pendingRename = name
                renameWait.restart()
            }
        }
        // An archive made or extracted here is selected once it shows up.
        function onArchived(path) { view.reveal([path]) }
    }
    /// Selects the items at `paths` that are in this folder once they show up (an archive just
    /// made, items another program asked to show).
    function reveal(paths) {
        const names = []
        for (const path of paths) {
            const slash = path.lastIndexOf("/")
            if (view.folderModel && path.substring(0, slash) === view.folderModel.folder) names.push(path.substring(slash + 1))
        }
        if (names.length > 0) {
            pendingSelect = names
            selectWait.restart()
        }
    }
    property var pendingSelect: []
    Timer {
        id: selectWait
        interval: 50
        repeat: true
        property int tries: 0
        onTriggered: {
            const rows = view.pendingSelect.map(name => view.folderModel.rowOfName(name)).filter(row => row >= 0)
            if (rows.length === view.pendingSelect.length || ++tries > 60) {
                stop()
                tries = 0
                if (rows.length > 0) {
                    view.folderModel.selectRows(rows, false)
                    view.current.currentIndex = rows[0]
                    view.current.positionViewAtIndex(rows[0], ListView.Contain)
                }
                view.pendingSelect = []
            }
        }
    }
    Timer {
        id: renameWait
        interval: 50
        repeat: true
        property int tries: 0
        onTriggered: {
            const row = view.folderModel.rowOfName(view.pendingRename)
            if (row >= 0) {
                stop()
                tries = 0
                view.pendingRename = ""
                view.folderModel.select(row)
                view.current.currentIndex = row
                view.current.positionViewAtIndex(row, ListView.Contain)
                view.renamingRow = row
            } else if (++tries > 60) {
                stop()
                tries = 0
            }
        }
    }
    function requestContext(row) {
        if (row >= 0 && !folderModel.isSelected(row)) folderModel.select(row)
        contextRequested(row)
    }

    // List view's columns after Name: Settings' order and widths, a copy while one is dragged.
    property var columns: AppSettings.listColumns
    property int nameWidth: AppSettings.listNameWidth
    // Name as shown: its chosen width, less what a narrow view lacks for the columns after it.
    // The headings and the rows both take this, so they line up at any width.
    readonly property int columnsWidth: {
        let sum = 0
        for (const column of columns) {
            if (column.shown === false || (column.key === "mode" && !showMode) || (column.key === "kind" && !showKind)) continue
            sum += column.width + (column.key === "size" ? (showGap ? 40 : 16) : 0)
        }
        return sum
    }
    readonly property int nameShown: Math.max(120, Math.min(nameWidth, list.width - 8 - columnsWidth))
    Connections {
        target: AppSettings
        function onChanged() {
            view.columns = Qt.binding(() => AppSettings.listColumns)
            view.nameWidth = Qt.binding(() => AppSettings.listNameWidth)
        }
    }
    function sizeColumn(index, width, keep) {
        const copy = columns.map(column => Object.assign({}, column))
        copy[index].width = Math.max(40, Math.min(400, Math.round(width)))
        columns = copy
        if (keep) AppSettings.listColumns = copy
    }
    // Moves the column at `from` to where `middle` (an x in the header) falls among the others.
    function moveColumn(from, middle) {
        let to = 0
        for (let i = 0; i < headings.count; ++i) {
            const other = headings.itemAt(i)
            if (i !== from && other.visible && other.x + other.width / 2 < middle) ++to
        }
        if (to === from) return
        const copy = columns.slice()
        const [moved] = copy.splice(from, 1)
        copy.splice(to, 0, moved)
        AppSettings.listColumns = copy
    }

    // List columns that give way as the view narrows.
    readonly property bool showGap: list.width >= 1000
    readonly property bool showMode: list.width >= 720
    readonly property bool showKind: list.width >= 600

    // A view chosen takes the keyboard. A pane whose view is fixed (Dual Pane's second) chooses
    // none: showing it must not take the keyboard from the pane in use.
    onModeChanged: if (forcedMode < 0) Qt.callLater(focusList)
    function focusList() {
        (mode === 2 ? columnsView : current).forceActiveFocus()
    }
    // A click on a row: it selects, and opens what Settings says opens with one click (files or
    // folders, in each view). A double click opens the rest.
    function rowClicked(model, row, modifiers) {
        click(model, row, modifiers)
        if (modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) return
        if (AppSettings.clicks(mode, !model.isFolder(row)) === 1) open(model, row)
    }
    function rowDoubleClicked(model, row) {
        if (AppSettings.clicks(mode, !model.isFolder(row)) === 2) open(model, row)
    }
    function open(model, row) {
        if (!model.isFolder(row)) fileActivated(model.pathAt(row))
        else if (mode === 2) browser.goColumnRow(model, row)
        else browser.goRow(row)
    }
    // What a click does to the selection.
    function click(model, row, modifiers) {
        if (modifiers & Qt.ControlModifier) model.toggle(row)
        else if (modifiers & Qt.ShiftModifier) model.extendTo(row)
        else model.select(row)
    }
    // Moves the keyboard's place by `step` rows, selecting there (Shift extends).
    function moveBy(target, step, modifiers) {
        const next = Math.max(0, Math.min(target.count - 1, target.currentIndex + step))
        target.currentIndex = next
        if (modifiers & Qt.ShiftModifier) folderModel.extendTo(next)
        else folderModel.select(next)
        target.positionViewAtIndex(next, ListView.Contain)
    }
    // 10xer's cursor, apart from the selection: the focused view's current row, or in Columns
    // a row of the last column.
    property int columnsCursor: -1
    function cursorRow() { return mode === 2 ? columnsCursor : current.currentIndex }
    function rowCount() { return folderModel ? folderModel.rowCount() : 0 }
    function setCursorRow(row) {
        if (mode === 2) {
            columnsCursor = row
            const last = columnsView.itemAtIndex(columnsView.count - 1)
            if (last) last.show(row)
        } else {
            current.currentIndex = row
            current.positionViewAtIndex(row, ListView.Contain)
        }
    }
    /// Rows a page holds: a screenful of rows, or of tiles in Icons.
    function pageRows() {
        if (mode === 1) return Math.max(1, Math.floor(grid.height / grid.cellHeight)) * grid.perRow
        return Math.max(1, Math.floor((mode === 2 ? columnsView.height : current.height) / Theme.rowHeight))
    }
    readonly property int perRow: mode === 1 ? grid.perRow : 1
    Connections {
        target: view.folderModel
        function onFolderChanged() { view.columnsCursor = -1 }
    }
    function tenxerKey(event) {
        const keys = view.Window.window ? view.Window.window.tenxer : undefined
        event.accepted = AppSettings.tenxer && keys !== undefined && keys !== null && keys.key(event, view)
    }
    function tenxerClaims(event) {
        const keys = view.Window.window ? view.Window.window.tenxer : undefined
        event.accepted = AppSettings.tenxer && keys !== undefined && keys !== null && keys.claims(event)
    }
    function openCurrent(target) {
        activate(target.currentIndex)
    }
    function activate(row) {
        if (row < 0) return
        if (folderModel.isFolder(row)) browser.goRow(row)
        else fileActivated(folderModel.pathAt(row))
    }

    Keys.onPressed: (event) => {
        // Typing a name filters the folder to what matches it.
        if (AppSettings.typeToFilter && !AppSettings.tenxer && mode !== 2 && event.text.length === 1 && event.text >= " " && event.text !== " " &&
                !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            filterField.text = event.text
            filterField.forceActiveFocus()
            folderModel.filter = event.text
            event.accepted = true
            return
        }
        if (event.matches(StandardKey.SelectAll)) { folderModel.selectAll(); event.accepted = true }
        else if (event.key === Qt.Key_Escape) { folderModel.clearSelection(); event.accepted = true }
        else if (event.key === Qt.Key_F2 && mode !== 2) { startRename(); event.accepted = true }
        // The menu key or Shift+F10: the current item's menu, or the folder's when there is none.
        else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
            const row = view.current && view.current.currentIndex >= 0 && view.current.currentIndex < view.current.count
                      ? view.current.currentIndex : -1
            requestContext(row)
            event.accepted = true
        }
    }

    // A right click on empty space (the headings' own right click opens the columns instead).
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (point) => {
            const onHeader = listHeader.visible && listHeader.contains(listHeader.mapFromItem(view, point.position))
            if (!onHeader) view.requestContext(-1)
        }
    }

    // A drop anywhere else goes into the folder shown.
    DropArea {
        anchors.fill: parent
        enabled: view.mode !== 2
        onDropped: (drop) => {
            const result = view.transfers.dropHere(drop.urls, view.folderModel)
            if (result !== Transfers.Refused) { drop.accept(); view.dropped(result, view.browser.location) }
        }
    }

    // A notice above the folder when an interrupted operation left originals here.
    Rectangle {
        id: leftoversNotice
        visible: view.folderModel !== null && view.folderModel.leftovers.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        height: visible ? 40 : 0
        radius: Theme.radius
        color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.10)
        border.width: 1
        border.color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.35)
        z: 2
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 6
            Icon { path: "M8 2.5 14 13H2zM8 6.5v3M8 11.5h.01"; color: Theme.warning }
            Text {
                Layout.fillWidth: true
                text: qsTr("Items left by an interrupted operation")
                color: Theme.text
                font.family: Theme.family
                font.pointSize: Theme.body
            }
            Button { text: qsTr("Review…"); onClicked: leftoversDialog.review() }
        }
    }
    LeftoversDialog {
        id: leftoversDialog
        ops: view.ops
        folderModel: view.folderModel
        listening: view.Window.window === null || view.Window.window.foremost !== false
    }

    // The filter typed over the folder.
    Rectangle {
        id: filterBar
        visible: view.folderModel !== null && view.folderModel.filter.length > 0
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        anchors.topMargin: leftoversNotice.visible ? 56 : 4
        width: 280
        height: 34
        radius: Theme.radius
        color: Theme.field
        border.width: 1
        border.color: Theme.selectionEdge
        z: 3
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 4
            spacing: 6
            Icon { path: "M2.5 3.5h11l-4.5 5v4l-2 1v-5z"; color: Theme.textDim; size: 14 }
            TextField {
                id: filterField
                objectName: "filterField"
                Layout.fillWidth: true
                color: Theme.text
                font.family: Theme.family
                font.pointSize: Theme.body
                placeholderText: qsTr("Filter")
                placeholderTextColor: Theme.textMute
                background: null
                onTextEdited: view.folderModel.filter = text
                Keys.onEscapePressed: { view.folderModel.filter = ""; view.focusList() }
                Keys.onDownPressed: view.focusList()
                Keys.onReturnPressed: view.focusList()
            }
            IconButton {
                width: 26; height: 26
                label: qsTr("Clear filter")
                iconPath: "m4.5 4.5 7 7M11.5 4.5l-7 7"
                onClicked: { view.folderModel.filter = ""; view.focusList() }
            }
        }
    }

    // List
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: leftoversNotice.visible ? 52 : 0
        visible: view.mode === 0
        spacing: 0

        // The headings, as GTK's column view: a click sorts (again turns it around), a divider at
        // each column's edge sizes it (a double click puts it back), a drag past a few pixels moves it.
        RowLayout {
            id: listHeader
            Layout.preferredHeight: 32
            Layout.leftMargin: 16
            // Narrow, it gives way (Name first) rather than widen the view.
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            clip: true
            spacing: 0
            Heading {
                title: qsTr("Name")
                sortKey: "name"
                Layout.preferredWidth: view.nameShown
                Layout.maximumWidth: view.nameShown
                Layout.minimumWidth: view.nameShown
                Divider {
                    onSized: (width) => view.nameWidth = Math.max(120, Math.min(1200, width))
                    onDone: AppSettings.listNameWidth = view.nameWidth
                    onReset: AppSettings.listNameWidth = 520
                    startWidth: view.nameShown
                }
            }
            Repeater {
                id: headings
                model: view.columns
                Heading {
                    id: heading
                    required property var modelData
                    required property int index
                    readonly property string key: modelData.key
                    readonly property int gap: key === "size" ? (view.showGap ? 40 : 16) : 0
                    title: key === "mode" ? qsTr("Mode") : key === "size" ? qsTr("Size") : key === "kind" ? qsTr("Kind") : qsTr("Modified")
                    sortKey: key === "size" ? "size" : key === "kind" ? "type" : key === "modified" ? "modified" : ""
                    rightAligned: key === "size"
                    trailing: gap
                    visible: modelData.shown !== false && (key !== "mode" || view.showMode) && (key !== "kind" || view.showKind)
                    Layout.preferredWidth: modelData.width + gap
                    Layout.maximumWidth: modelData.width + gap
                    // Moved: dropped where its middle is among the others.
                    movable: true
                    onMoved: (by) => view.moveColumn(heading.index, heading.x + heading.width / 2 + by)
                    Divider {
                        startWidth: heading.modelData.width + heading.gap
                        onSized: (width) => view.sizeColumn(heading.index, width - heading.gap)
                        onDone: AppSettings.listColumns = view.columns
                        onReset: view.sizeColumn(heading.index, AppSettings.defaultColumnWidth(heading.key), true)
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }
        ListView {
            id: list
            objectName: "fileList"
            Accessible.role: Accessible.List
            Accessible.name: view.folderModel ? view.folderModel.folderName : ""
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            clip: true
            reuseItems: true
            cacheBuffer: 600
            focus: view.mode === 0
            interactive: false
            model: view.folderModel
            currentIndex: -1
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: FileRow {
                width: ListView.view.width
                showGap: view.showGap
                showMode: view.showMode
                showKind: view.showKind
                columns: view.columns
                nameWidth: view.nameShown
                id: rowItem
                editing: index >= 0 && index === view.renamingRow
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
                DragHandler {
                    target: null
                    enabled: !rowItem.editing
                    onActiveChanged: active ? view.startDrag(rowItem, rowItem.index) : (rowItem.Drag.active = false)
                }
                DropArea {
                    anchors.fill: parent
                    enabled: rowItem.isFolder
                    onDropped: (drop) => {
                        const result = view.transfers.dropInto(drop.urls, view.folderModel, rowItem.index)
                        if (result !== Transfers.Refused) { drop.accept(); view.dropped(result, view.folderModel.pathAt(rowItem.index)) }
                    }
                    Rectangle { anchors.fill: parent; radius: Theme.radius; color: "transparent"; border.width: parent.containsDrag ? 1 : 0; border.color: Theme.accent }
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    // Taken by the item, so the empty space's menu doesn't open over its own.
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: { list.currentIndex = rowItem.index; view.requestContext(rowItem.index) }
                }
                onRenameAccepted: (name) => view.finishRename(name)
                onRenameCancelled: { view.renamingRow = -1; view.focusList() }
                onClicked: (modifiers) => { list.currentIndex = index; view.rowClicked(view.folderModel, index, modifiers); list.forceActiveFocus() }
                onActivated: view.rowDoubleClicked(view.folderModel, index)
            }
            Keys.onPressed: (event) => view.tenxerKey(event)
            Keys.onShortcutOverride: (event) => view.tenxerClaims(event)
            highlight: TenXerCursor {}
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 0
            Keys.onUpPressed: (event) => view.moveBy(list, -1, event.modifiers)
            Keys.onDownPressed: (event) => view.moveBy(list, 1, event.modifiers)
            Keys.onReturnPressed: view.openCurrent(list)
            Keys.onEnterPressed: view.openCurrent(list)
            RubberBand {
                anchors.fill: parent
                view: list
                rowAt: (x, y) => list.indexAt(x, y)
                rowsIn: (rect) => {
                    const first = Math.max(0, Math.floor(rect.y / Theme.rowHeight))
                    const last = Math.min(list.count - 1, Math.floor((rect.y + rect.height) / Theme.rowHeight))
                    const rows = []
                    for (let row = first; row <= last; ++row) rows.push(row)
                    return rows
                }
                onSelected: (rows, add) => view.folderModel.selectRows(rows, add)
                onCleared: view.folderModel.clearSelection()
            }
        }
    }

    // Icons view's bar, as legacy's: the folder and its count, the icon size, the order.
    RowLayout {
        id: iconsBar
        visible: view.mode === 1
        anchors.top: parent.top
        anchors.topMargin: leftoversNotice.visible ? 52 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 20
        anchors.rightMargin: 12
        height: 44
        spacing: 8
        Text {
            text: view.browser ? view.browser.title : ""
            color: Theme.text
            font.family: Theme.family
            font.pointSize: Theme.body * 1.077
            font.weight: Font.DemiBold
            elide: Text.ElideMiddle
            Layout.maximumWidth: 360
        }
        Text {
            text: view.folderModel ? qsTr("%n items", "", view.folderModel.count) : ""
            color: Theme.textMute
            font.family: Theme.family
            font.pointSize: Theme.small
        }
        Item { Layout.fillWidth: true }
        Icon { name: "image-x-generic-symbolic"; path: "M3.5 3h9A1.5 1.5 0 0 1 14 4.5v7a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 2 11.5v-7A1.5 1.5 0 0 1 3.5 3z"; size: 12; color: Theme.textMute }
        Slider {
            id: sizeSlider
            Layout.preferredWidth: 110
            from: 32
            to: 160
            stepSize: 8
            value: view.browser ? view.browser.iconSize : 64
            onMoved: if (view.browser) view.browser.iconSize = value
            Accessible.name: qsTr("Icon size")
            background: Rectangle {
                x: sizeSlider.leftPadding
                y: sizeSlider.topPadding + sizeSlider.availableHeight / 2 - height / 2
                width: sizeSlider.availableWidth
                height: 4
                radius: 2
                color: Theme.field
                Rectangle { width: sizeSlider.visualPosition * parent.width; height: parent.height; radius: 2; color: Theme.accent }
            }
            handle: Rectangle {
                x: sizeSlider.leftPadding + sizeSlider.visualPosition * (sizeSlider.availableWidth - width)
                y: sizeSlider.topPadding + sizeSlider.availableHeight / 2 - height / 2
                width: 14; height: 14; radius: 7
                color: Theme.text
                border.width: 2
                border.color: Theme.accent
            }
        }
        Icon { name: "image-x-generic-symbolic"; path: "M3.5 3h9A1.5 1.5 0 0 1 14 4.5v7a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 2 11.5v-7A1.5 1.5 0 0 1 3.5 3z"; size: 16; color: Theme.textMute }
        Button {
            id: sortButton
            Layout.leftMargin: 8
            iconName: view.folderModel && view.folderModel.sortDescending ? "view-sort-descending-symbolic" : "view-sort-ascending-symbolic"
            text: !view.folderModel ? "" : view.folderModel.sortKey === "size" ? qsTr("Size") : view.folderModel.sortKey === "type" ? qsTr("Kind")
                : view.folderModel.sortKey === "modified" ? qsTr("Modified") : qsTr("Name")
            menu: true
            onClicked: sortMenu.popup(sortButton, 0, sortButton.height + 4)
        }
    }
    ContextMenu {
        id: sortMenu
        // A Menu lays out the rows an Instantiator puts in (not a Repeater's).
        Instantiator {
            model: [{ key: "name", label: qsTr("Name") }, { key: "size", label: qsTr("Size") },
                    { key: "type", label: qsTr("Kind") }, { key: "modified", label: qsTr("Modified") }]
            onObjectAdded: (index, item) => sortMenu.insertItem(index, item)
            onObjectRemoved: (index, item) => sortMenu.removeItem(item)
            delegate: MenuRow {
                required property var modelData
                text: modelData.label
                checkable: true
                checked: view.folderModel !== null && view.folderModel.sortKey === modelData.key
                onTriggered: view.browser.sortExactly(modelData.key, view.folderModel.sortDescending)
            }
        }
        MenuRule {}
        MenuRow {
            text: qsTr("Descending")
            checkable: true
            checked: view.folderModel !== null && view.folderModel.sortDescending
            onTriggered: view.browser.sortExactly(view.folderModel.sortKey, !view.folderModel.sortDescending)
        }
    }

    // Icons
    GridView {
        id: grid
        objectName: "fileGrid"
        Accessible.role: Accessible.List
        Accessible.name: view.folderModel ? view.folderModel.folderName : ""
        anchors.fill: parent
        anchors.margins: 12
        anchors.topMargin: iconsBar.anchors.topMargin + iconsBar.height + 4
        visible: view.mode === 1
        clip: true
        focus: view.mode === 1
        interactive: false
        // Only a shown grid holds the model, so a hidden view asks for no rows.
        model: visible ? view.folderModel : null
        // The icon size is the folder's own (Ctrl+scroll, Ctrl+= and Ctrl+-).
        readonly property int iconSize: view.browser ? view.browser.iconSize : 64
        // A card a third wider than high, then two lines of name and a count under it.
        cellWidth: Math.round((iconSize + 48) * 1.33) + 14
        cellHeight: iconSize + 48 + 70
        currentIndex: -1
        ScrollBar.vertical: ScrollBar {}
        readonly property int perRow: Math.max(1, Math.floor(width / cellWidth))
        delegate: FileTile {
            width: GridView.view.cellWidth - 8
            height: GridView.view.cellHeight - 8
            iconSize: grid.iconSize
            id: tileItem
            editing: index >= 0 && index === view.renamingRow
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            DragHandler {
                target: null
                enabled: !tileItem.editing
                onActiveChanged: active ? view.startDrag(tileItem, tileItem.index) : (tileItem.Drag.active = false)
            }
            DropArea {
                anchors.fill: parent
                enabled: tileItem.isFolder
                onDropped: (drop) => {
                    const result = view.transfers.dropInto(drop.urls, view.folderModel, tileItem.index)
                    if (result !== Transfers.Refused) { drop.accept(); view.dropped(result, view.folderModel.pathAt(tileItem.index)) }
                }
                Rectangle { anchors.fill: parent; radius: 11; color: "transparent"; border.width: parent.containsDrag ? 1 : 0; border.color: Theme.accent }
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                // Taken by the item, so the empty space's menu doesn't open over its own.
                gesturePolicy: TapHandler.ReleaseWithinBounds
                onTapped: { grid.currentIndex = tileItem.index; view.requestContext(tileItem.index) }
            }
            onRenameAccepted: (name) => view.finishRename(name)
            onRenameCancelled: { view.renamingRow = -1; view.focusList() }
            onClicked: (modifiers) => { grid.currentIndex = index; view.rowClicked(view.folderModel, index, modifiers); grid.forceActiveFocus() }
            onActivated: view.rowDoubleClicked(view.folderModel, index)
        }
        WheelHandler {
            acceptedModifiers: Qt.ControlModifier
            onWheel: (event) => view.browser.zoom(event.angleDelta.y > 0 ? 1 : -1)
        }
        Keys.onPressed: (event) => view.tenxerKey(event)
        Keys.onShortcutOverride: (event) => view.tenxerClaims(event)
        highlight: TenXerCursor {}
        highlightFollowsCurrentItem: true
        highlightMoveDuration: 0
        Keys.onLeftPressed: (event) => view.moveBy(grid, -1, event.modifiers)
        Keys.onRightPressed: (event) => view.moveBy(grid, 1, event.modifiers)
        Keys.onUpPressed: (event) => view.moveBy(grid, -grid.perRow, event.modifiers)
        Keys.onDownPressed: (event) => view.moveBy(grid, grid.perRow, event.modifiers)
        Keys.onReturnPressed: view.openCurrent(grid)
        Keys.onEnterPressed: view.openCurrent(grid)
        RubberBand {
            anchors.fill: parent
            view: grid
            rowAt: (x, y) => grid.indexAt(x, y)
            rowsIn: (rect) => {
                const rows = []
                const firstRow = Math.max(0, Math.floor(rect.y / grid.cellHeight))
                const lastRow = Math.floor((rect.y + rect.height) / grid.cellHeight)
                const firstColumn = Math.max(0, Math.floor(rect.x / grid.cellWidth))
                const lastColumn = Math.min(grid.perRow - 1, Math.floor((rect.x + rect.width) / grid.cellWidth))
                for (let r = firstRow; r <= lastRow; ++r)
                    for (let c = firstColumn; c <= lastColumn; ++c) {
                        const at = r * grid.perRow + c
                        if (at < grid.count) rows.push(at)
                    }
                return rows
            }
            onSelected: (rows, add) => view.folderModel.selectRows(rows, add)
            onCleared: view.folderModel.clearSelection()
        }
    }

    // A List column's heading: a click sorts by it (when it sorts), again turns it around.
    component Heading: Item {
        id: heading
        objectName: "heading:" + sortKey
        property string title
        property string sortKey
        property bool rightAligned: false
        /// Room kept after it (Size's gap).
        property int trailing: 0
        readonly property bool sorted: view.folderModel !== null && sortKey.length > 0 && sortKey === view.folderModel.sortKey
        /// A drag past a few pixels moves it (`moved` with how far); short of that it's a click.
        property bool movable: false
        signal moved(real by)
        implicitHeight: 32
        z: press.dragging ? 2 : 0
        transform: Translate { x: press.dragging ? press.by : 0 }
        Rectangle {
            anchors.fill: parent
            anchors.rightMargin: 4
            radius: Theme.radius
            color: hover.hovered && heading.sortKey.length > 0 ? Theme.hover : "transparent"
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: heading.trailing + 8
            spacing: 6
            layoutDirection: heading.rightAligned ? Qt.RightToLeft : Qt.LeftToRight
            Text {
                text: heading.title
                color: heading.sorted || hover.hovered ? Theme.text : Theme.textDim
                font.family: Theme.family
                font.pointSize: Theme.tiny
                font.weight: Font.DemiBold
            }
            Icon {
                visible: heading.sorted
                name: view.folderModel && view.folderModel.sortDescending ? "pan-down-symbolic" : "pan-up-symbolic"
                path: view.folderModel && view.folderModel.sortDescending ? "m4 6 4 4 4-4" : "m4 10 4-4 4 4"
                color: Theme.accent
                size: 12
                strokeWidth: 2
            }
            Item { Layout.fillWidth: true }
        }
        HoverHandler { id: hover; cursorShape: press.dragging ? Qt.ClosedHandCursor : heading.sortKey.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
        // One handler decides on release, so a hand that wanders a little still sorts.
        MouseArea {
            id: press
            property real from
            property real by: 0
            property bool dragging: false
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            // In the window's coordinates: the heading itself slides while it's dragged.
            onPressed: (mouse) => { from = mapToItem(null, mouse.x, 0).x; by = 0; dragging = false }
            onPositionChanged: (mouse) => {
                by = mapToItem(null, mouse.x, 0).x - from
                if (heading.movable && pressedButtons & Qt.LeftButton && Math.abs(by) > 24) dragging = true
            }
            onReleased: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    const at = mapToItem(null, mouse.x, mouse.y)
                    view.columnsRequested(at.x, at.y)
                }
                else if (dragging) heading.moved(by)
                else if (heading.sortKey.length > 0) view.browser.sortBy(heading.sortKey)
                dragging = false
                by = 0
            }
            onCanceled: { dragging = false; by = 0 }
        }
    }
    // The edge of a List column: a divider always shown, brighter under the pointer, that sizes it.
    component Divider: Item {
        id: divider
        property int startWidth
        signal sized(int width)
        signal done()
        signal reset()
        anchors.right: parent.right
        anchors.rightMargin: -5
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 10
        z: 3
        Rectangle {
            anchors.centerIn: parent
            width: edgeHover.hovered || sizing.active ? 2 : 1
            height: edgeHover.hovered || sizing.active ? parent.height - 8 : 14
            radius: 1
            color: edgeHover.hovered || sizing.active ? Theme.accent : Theme.panelEdge
        }
        HoverHandler { id: edgeHover; cursorShape: Qt.SplitHCursor }
        property int from
        DragHandler {
            id: sizing
            target: null
            yAxis.enabled: false
            dragThreshold: 1
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onActiveChanged: active ? divider.from = divider.startWidth : divider.done()
            onTranslationChanged: if (active) divider.sized(divider.from + translation.x)
        }
        TapHandler { onDoubleTapped: divider.reset() }
    }

    // Compact List: small icons and names in columns that fill top to bottom, scrolled sideways.
    GridView {
        id: compact
        objectName: "fileCompact"
        Accessible.role: Accessible.List
        Accessible.name: view.folderModel ? view.folderModel.folderName : ""
        anchors.fill: parent
        anchors.margins: 12
        visible: view.mode === 3
        clip: true
        focus: view.mode === 3
        flow: GridView.FlowTopToBottom
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? view.folderModel : null
        cellWidth: 260
        cellHeight: Theme.rowHeight - 4
        currentIndex: -1
        ScrollBar.horizontal: ScrollBar {}
        readonly property int perColumn: Math.max(1, Math.floor(height / cellHeight))
        delegate: Rectangle {
            id: compactItem
            required property int index
            required property string name
            required property bool isFolder
            required property bool loaded
            required property bool selected
            required property string customColor
            required property string customIcon
            required property int clipMark
            readonly property bool editing: index >= 0 && index === view.renamingRow
            Accessible.role: Accessible.ListItem
            Accessible.name: loaded ? name : ""
            Accessible.selectable: true
            Accessible.selected: selected
            width: GridView.view.cellWidth - 6
            height: GridView.view.cellHeight - 2
            radius: Theme.radius
            color: selected ? Theme.selection : compactHover.hovered ? Theme.hover : "transparent"
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            HoverHandler { id: compactHover }
            DragHandler {
                target: null
                enabled: !compactItem.editing
                onActiveChanged: active ? view.startDrag(compactItem, compactItem.index) : (compactItem.Drag.active = false)
            }
            DropArea {
                anchors.fill: parent
                enabled: compactItem.isFolder
                onDropped: (drop) => {
                    const result = view.transfers.dropInto(drop.urls, view.folderModel, compactItem.index)
                    if (result !== Transfers.Refused) { drop.accept(); view.dropped(result, view.folderModel.pathAt(compactItem.index)) }
                }
                Rectangle { anchors.fill: parent; radius: Theme.radius; color: "transparent"; border.width: parent.containsDrag ? 1 : 0; border.color: Theme.accent }
            }
            TapHandler {
                onTapped: (point) => { compact.currentIndex = compactItem.index; view.rowClicked(view.folderModel, compactItem.index, point.modifiers); compact.forceActiveFocus() }
                onDoubleTapped: view.rowDoubleClicked(view.folderModel, compactItem.index)
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                // Taken by the item, so the empty space's menu doesn't open over its own.
                gesturePolicy: TapHandler.ReleaseWithinBounds
                onTapped: { compact.currentIndex = compactItem.index; view.requestContext(compactItem.index) }
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8
                Icon {
                    visible: !compactItem.customIcon.startsWith("emoji:")
                    size: 14
                    color: compactItem.customColor.length > 0 ? compactItem.customColor : compactItem.isFolder ? Theme.accent : Theme.folderIcon
                    path: compactItem.customIcon.length > 0 ? compactItem.customIcon
                        : compactItem.isFolder ? "M2 4.5h4l1.5 1.5H14v6.5H2z" : "M4 2h5l3 3v9H4zM9 2v3h3"
                    ClipBadge { mark: compactItem.clipMark; edge: 10; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -4 }
                }
                Text {
                    visible: compactItem.customIcon.startsWith("emoji:")
                    text: compactItem.customIcon.substring(6)
                    font.pixelSize: 12
                }
                Text {
                    visible: !compactItem.editing
                    Layout.fillWidth: true
                    // 10xer's find marks what matched.
                    readonly property string found: AppSettings.tenxer && compactItem.Window.window && compactItem.Window.window.tenxer ? compactItem.Window.window.tenxer.found : ""
                    textFormat: found.length > 0 ? Text.StyledText : Text.PlainText
                    text: !compactItem.loaded ? "" : found.length > 0 ? Theme.marked(compactItem.name, found) : compactItem.name
                    elide: Text.ElideMiddle
                    color: Theme.text
                    font.family: Theme.family
                    font.pointSize: Theme.body
                }
                NameEditor {
                    visible: compactItem.editing
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    original: compactItem.name
                    isFolder: compactItem.isFolder
                    onVisibleChanged: if (visible) begin()
                    onCommitted: (name) => view.finishRename(name)
                    onCancelled: { view.renamingRow = -1; view.focusList() }
                }
            }
        }
        Keys.onUpPressed: (event) => view.moveBy(compact, -1, event.modifiers)
        Keys.onDownPressed: (event) => view.moveBy(compact, 1, event.modifiers)
        Keys.onLeftPressed: (event) => view.moveBy(compact, -compact.perColumn, event.modifiers)
        Keys.onRightPressed: (event) => view.moveBy(compact, compact.perColumn, event.modifiers)
        Keys.onPressed: (event) => view.tenxerKey(event)
        Keys.onShortcutOverride: (event) => view.tenxerClaims(event)
        highlight: TenXerCursor {}
        highlightFollowsCurrentItem: true
        highlightMoveDuration: 0
        Keys.onReturnPressed: view.openCurrent(compact)
        Keys.onEnterPressed: view.openCurrent(compact)
    }

    // Gallery: the item the keyboard is on, large, over a strip of the folder's items.
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        visible: view.mode === 4
        spacing: 10
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.radius + 4
            color: Theme.window
            border.width: 1
            border.color: Theme.panelEdge
            clip: true
            Loader {
                anchors.fill: parent
                active: view.mode === 4 && view.preview !== null
                sourceComponent: PreviewContent { preview: view.preview; closable: false }
            }
        }
        ListView {
            id: strip
            objectName: "fileStrip"
            Accessible.role: Accessible.List
            Accessible.name: view.folderModel ? view.folderModel.folderName : ""
            Layout.fillWidth: true
            Layout.preferredHeight: 116
            orientation: ListView.Horizontal
            clip: true
            spacing: 6
            focus: view.mode === 4
            boundsBehavior: Flickable.StopAtBounds
            model: view.mode === 4 ? view.folderModel : null
            currentIndex: -1
            ScrollBar.horizontal: ScrollBar {}
            delegate: FileTile {
                id: stripItem
                width: 104
                height: 104
                // A frame of 72, its name under it.
                iconSize: 24
                editing: index >= 0 && index === view.renamingRow
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
                DragHandler {
                    target: null
                    enabled: !stripItem.editing
                    onActiveChanged: active ? view.startDrag(stripItem, stripItem.index) : (stripItem.Drag.active = false)
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    // Taken by the item, so the empty space's menu doesn't open over its own.
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: { strip.currentIndex = stripItem.index; view.requestContext(stripItem.index) }
                }
                onRenameAccepted: (name) => view.finishRename(name)
                onRenameCancelled: { view.renamingRow = -1; view.focusList() }
                onClicked: (modifiers) => { strip.currentIndex = index; view.rowClicked(view.folderModel, index, modifiers); strip.forceActiveFocus() }
                onActivated: view.rowDoubleClicked(view.folderModel, index)
            }
            Keys.onLeftPressed: (event) => view.moveBy(strip, -1, event.modifiers)
            Keys.onRightPressed: (event) => view.moveBy(strip, 1, event.modifiers)
            Keys.onPressed: (event) => view.tenxerKey(event)
            Keys.onShortcutOverride: (event) => view.tenxerClaims(event)
            highlight: TenXerCursor {}
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 0
            Keys.onReturnPressed: view.openCurrent(strip)
            Keys.onEnterPressed: view.openCurrent(strip)
        }
    }

    // Columns
    ListView {
        id: columnsView
        objectName: "columns"
        Accessible.role: Accessible.List
        Accessible.name: view.folderModel ? view.folderModel.folderName : ""
        anchors.fill: parent
        anchors.topMargin: 6
        visible: view.mode === 2
        orientation: ListView.Horizontal
        clip: true
        focus: view.mode === 2
        boundsBehavior: Flickable.StopAtBounds
        model: visible && view.browser ? view.browser.columns : null
        Keys.onPressed: (event) => view.tenxerKey(event)
        Keys.onShortcutOverride: (event) => view.tenxerClaims(event)
        ScrollBar.horizontal: ScrollBar {}
        // The newest column stays in view.
        onCountChanged: Qt.callLater(() => positionViewAtEnd())
        delegate: FolderColumn {
            height: ListView.view.height
            last: index === ListView.view.count - 1
            cursor: last && AppSettings.tenxer ? view.columnsCursor : -1
            onOpenRow: (row) => view.browser.goColumnRow(folderModel, row)
            onClickRow: (row, modifiers) => view.rowClicked(folderModel, row, modifiers)
            onDoubleClickRow: (row) => view.rowDoubleClicked(folderModel, row)
            onMenuRow: (row) => {
                if (folderModel === view.folderModel) {
                    view.requestContext(row)
                } else {
                    view.pathMenuRequested(folderModel.pathAt(row), folderModel.isFolder(row))
                }
            }
        }
    }

    // Icons view's selection bar, floating over the bottom, as legacy's: what's selected and what
    // to do with it.
    Rectangle {
        visible: view.mode === 1 && view.selectionCount > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        width: selectionRow.implicitWidth + 16
        height: 46
        radius: SystemTheme.radiusCard
        color: Theme.raised
        border.width: 1
        border.color: Theme.panelEdge
        z: 5
        RowLayout {
            id: selectionRow
            anchors.centerIn: parent
            spacing: 4
            Text {
                Layout.leftMargin: 6
                Layout.rightMargin: 8
                text: qsTr("%n selected", "", view.selectionCount)
                color: Theme.text
                font.family: Theme.family
                font.pointSize: Theme.body
                font.weight: Font.DemiBold
            }
            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Theme.panelEdge }
            SelectionButton { text: qsTr("Copy"); iconName: "edit-copy-symbolic"; onClicked: view.selectionAction("copy") }
            SelectionButton { text: qsTr("Move to…"); iconName: "go-jump-symbolic"; onClicked: view.selectionAction("move") }
            SelectionButton { text: qsTr("Compress"); iconName: "package-x-generic-symbolic"; onClicked: view.selectionAction("compress") }
            SelectionButton { text: qsTr("Move to Trash"); iconName: "user-trash-symbolic"; danger: true; onClicked: view.selectionAction("trash") }
            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Theme.panelEdge }
            IconButton { iconName: "window-close-symbolic"; iconPath: "m4 4 8 8M12 4l-8 8"; label: qsTr("Clear Selection"); onClicked: view.folderModel.clearSelection() }
        }
    }
    component SelectionButton: AbstractButton {
        id: action
        property string iconName
        property bool danger: false
        implicitHeight: 32
        implicitWidth: actionRow.implicitWidth + 20
        background: Rectangle { radius: Theme.radius; color: action.hovered ? (action.danger ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.14) : Theme.hover) : "transparent" }
        contentItem: Item {
            RowLayout {
                id: actionRow
                anchors.centerIn: parent
                spacing: 8
                Icon { name: action.iconName; color: action.danger ? Theme.danger : Theme.textDim }
                Text { text: action.text; color: action.danger ? Theme.danger : Theme.text; font.family: Theme.family; font.pointSize: Theme.body; font.weight: Font.DemiBold }
            }
        }
    }

    // An empty or unreadable folder says so in every view (Columns shows its own columns), and a
    // slow one shows it's being read.
    ColumnLayout {
        id: emptyState
        readonly property bool failed: view.folderModel !== null && view.folderModel.error.length > 0
        readonly property bool empty: view.folderModel !== null && !view.folderModel.loading && view.folderModel.count === 0
        visible: view.mode !== 2 && (failed || empty)
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        spacing: 6
        z: 4
        Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 4
            size: 40
            name: emptyState.failed ? "dialog-warning-symbolic" : "folder-symbolic"
            path: "M2 4.5h4l1.5 1.5H14v6.5H2z"
            color: Theme.textMute
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: emptyState.failed ? qsTr("Can’t show this folder") : qsTr("This folder is empty")
            color: Theme.text
            font.family: Theme.family
            font.pointSize: Theme.body * 1.154
            font.weight: Font.DemiBold
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: emptyState.failed ? view.folderModel.error : qsTr("Drop files here, or make a folder with Ctrl+Shift+N")
            color: Theme.textDim
            font.family: Theme.family
            font.pointSize: Theme.body
        }
    }
    BusyIndicator {
        anchors.centerIn: parent
        z: 4
        width: 32
        height: 32
        running: view.folderModel !== null && view.folderModel.loading && view.folderModel.count === 0
        visible: running && slowRead.done
        palette.dark: Theme.accent
        Timer { id: slowRead; property bool done: false; interval: 300; running: parent.running; onTriggered: done = true; onRunningChanged: if (!running) done = false }
    }
}
