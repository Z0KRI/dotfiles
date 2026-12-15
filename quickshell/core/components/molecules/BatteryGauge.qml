// MOLÉCULA: la batería de una pieza (un AirPod, el estuche…), como en el
// menú de macOS: el ícono de pila según el nivel, el porcentaje y debajo qué
// pieza es. Cargando, la pila lleva el rayo.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Column {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string label: ""
    property real level: 0          // 0 a 1
    property bool charging: false

    // Blanco sobre vidrio en el Centro de control; el texto de la ventana en
    // Ajustes.
    property color contentColor: Theme.glass.content
    property color mutedColor: Theme.glass.contentMuted

    readonly property bool low: root.level <= 0.2 && !root.charging

    width: root.ui.px(64)
    spacing: root.ui.px(2)

    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        icon: Theme.batteryIcon(root.level, root.charging)
        size: root.ui.px(18)
        color: root.low ? Theme.colors.error : root.contentColor
    }

    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Math.round(root.level * 100) + "%"
        color: root.contentColor
        font.pixelSize: root.ui.font.small + 1
        font.weight: Font.DemiBold
    }

    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label
        color: root.mutedColor
        font.pixelSize: root.ui.font.small
    }
}
