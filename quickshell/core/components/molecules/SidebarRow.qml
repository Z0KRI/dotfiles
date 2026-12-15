// MOLÉCULA: una sección en la barra lateral de Ajustes: cuadrito de color y
// nombre. La elegida se pinta del color de acento con el texto en blanco.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property color tint: Theme.colors.accent
    property string iconFamily: Theme.font.icon
    property string text: ""
    property bool selected: false

    signal activated()

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(200)
    implicitHeight: root.ui.px(30)
    radius: root.ui.px(7)

    // "Apagado" es el mismo color con alfa 0: así la transición no pasa por negro.
    color: {
        if (root.selected)
            return Theme.colors.accent;
        if (hover.hovered)
            return Theme.window.hover;
        return Qt.alpha(Theme.window.hover, 0);
    }

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    SymbolTile {
        id: tile

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(7)
        anchors.verticalCenter: parent.verticalCenter
        size: root.ui.px(20)
        icon: root.icon
        tint: root.tint
        fontFamily: root.iconFamily
    }

    Label {
        anchors.left: tile.right
        anchors.leftMargin: root.ui.px(9)
        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(8)
        anchors.verticalCenter: parent.verticalCenter

        text: root.text
        color: root.selected ? "white" : Theme.window.text
        font.pixelSize: root.ui.window.fontBody
        font.weight: root.selected ? Font.Medium : Font.Normal
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.activated()
    }
}
