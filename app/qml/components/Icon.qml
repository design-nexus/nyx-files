// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Shapes
import QtQuick.Window

import NyxFiles
import NyxFiles.System

// An icon from the desktop's icon theme by `name` (a symbolic one is drawn in `color`, a full
// colour one when `colored`), else a stroke icon drawn from SVG path data on a 16×16 grid.
Item {
    id: icon

    property string name
    property bool colored: false
    property string path
    property color color: Theme.textDim
    property color fill: "transparent"
    property real strokeWidth: 1.4
    property int size: Theme.iconSize
    // A row still loading gives no name (undefined, which a string property spells out).
    readonly property string themeName: name === "undefined" || name.length === 0 ? ""
                                     : (IconTheme.generation, IconTheme.has(name)) ? name : ""
    readonly property bool themed: themeName.length > 0 && themedImage.status === Image.Ready

    function hex(value) {
        const part = (channel) => ("0" + Math.round(channel * 255).toString(16)).slice(-2)
        return part(value.r) + part(value.g) + part(value.b)
    }

    implicitWidth: size
    implicitHeight: size

    Image {
        id: themedImage
        anchors.fill: parent
        visible: icon.themed
        opacity: icon.colored ? 1 : icon.color.a
        source: icon.themeName.length === 0 ? ""
              : "image://icon/" + icon.themeName + (icon.colored ? "" : "/" + icon.hex(icon.color))
                + "?g=" + IconTheme.generation + "-" + SystemTheme.generation
        sourceSize: Qt.size(icon.size * Screen.devicePixelRatio, icon.size * Screen.devicePixelRatio)
        smooth: true
        asynchronous: false
        cache: true
    }

    Shape {
        anchors.fill: parent
        visible: !icon.themed && icon.path.length > 0
        preferredRendererType: Shape.CurveRenderer
        transform: Scale { xScale: icon.size / 16; yScale: icon.size / 16 }

        ShapePath {
            strokeColor: icon.color
            strokeWidth: icon.strokeWidth
            fillColor: icon.fill
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.path }
        }
    }
}
