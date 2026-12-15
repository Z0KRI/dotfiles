// MOLÉCULA: un botón chico que se queda encendido o apagado (ej. los números
// de escritorio). Encendido: color de acento con texto blanco.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string text: ""
    property bool checked: false

    signal toggled()

    implicitWidth: Math.max(root.ui.px(26), label.implicitWidth + root.ui.px(14))
    implicitHeight: root.ui.px(26)
    radius: root.ui.px(7)

    color: root.checked ? Theme.colors.accent : Theme.window.control

    Behavior on color {
        ColorAnimation { duration: 140 }
    }

    Label {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.checked ? "white" : Theme.window.text
        font.pixelSize: root.ui.window.fontBody - 1
        font.weight: Font.Medium
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.toggled()
    }
}
