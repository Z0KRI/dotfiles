// MOLÉCULA: un aviso de la barra lateral de Ajustes, debajo de tu perfil,
// como "Actualización de software disponible  ①" en macOS: texto (hasta dos
// líneas) y el contador rojo. Todo el renglón es clicable.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string text: ""
    property int count: 1

    signal activated()

    width: parent ? parent.width : implicitWidth
    implicitHeight: Math.max(root.ui.px(30), label.implicitHeight + root.ui.px(10))
    radius: root.ui.px(7)
    color: hover.hovered ? Theme.window.hover : Qt.alpha(Theme.window.hover, 0)

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Label {
        id: label

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(9)
        anchors.right: badge.left
        anchors.rightMargin: root.ui.px(8)
        anchors.verticalCenter: parent.verticalCenter

        text: root.text
        color: Theme.window.text
        font.pixelSize: root.ui.window.fontBody
        wrapMode: Text.WordWrap
        maximumLineCount: 2
    }

    CountBadge {
        id: badge

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(8)
        anchors.verticalCenter: parent.verticalCenter
        count: root.count
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.activated()
    }
}
