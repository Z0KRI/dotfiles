// MOLÉCULA: una opción de "Tamaño" en Pantallas, como las de macOS: una
// ventanita con "Aa" (más grande mientras más grande es la escala) y debajo
// cómo se ve el escritorio con ella ("2048 × 1152").
//
// `weight` va de 0 (más espacio: letra chica) a 1 (texto más grande).

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property real weight: 0.5
    property string text: ""
    property bool selected: false

    signal activated()

    implicitWidth: root.ui.px(74)
    implicitHeight: thumb.height + root.ui.px(6) + label.implicitHeight

    Rectangle {
        id: thumb

        anchors.horizontalCenter: parent.horizontalCenter
        width: root.ui.px(64)
        height: root.ui.px(44)
        radius: root.ui.px(8)
        color: Theme.window.control
        border.width: root.selected ? 2.5 : 1
        border.color: root.selected ? Theme.colors.accent : Theme.window.controlBorder

        Label {
            anchors.centerIn: parent
            text: "Aa"
            color: Theme.window.text
            font.pixelSize: root.ui.text(9 + root.weight * 13)
            font.weight: Font.DemiBold
        }
    }

    Label {
        id: label

        anchors.top: thumb.bottom
        anchors.topMargin: root.ui.px(6)
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.text
        color: root.selected ? Theme.window.text : Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption
        font.weight: root.selected ? Font.DemiBold : Font.Normal
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.activated()
    }
}
