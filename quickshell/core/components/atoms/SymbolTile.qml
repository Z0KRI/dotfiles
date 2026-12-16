// ÁTOMO: el cuadrito de color con un ícono blanco de Ajustes (el de la barra
// lateral de macOS). Golden Gate les devolvió el color: cada sección se
// reconoce de reojo por su tinte.
//
// El relieve es un degradado de arriba hacia abajo. Se aclara con Qt.tint y no
// con Qt.lighter: lighter multiplica, y un negro multiplicado sigue negro.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property color tint: Theme.colors.accent
    property int size: root.ui.px(20)
    property string fontFamily: Theme.font.icon
    property real iconScale: 0.6

    // Blanco, salvo los logos que son un símbolo de color (AppGlyphs.ink).
    property color iconColor: "white"

    implicitWidth: root.size
    implicitHeight: root.size
    radius: Math.round(root.size * 0.24)

    gradient: Gradient {
        GradientStop { position: 0; color: Qt.tint(root.tint, Qt.rgba(1, 1, 1, 0.18)) }
        GradientStop { position: 1; color: root.tint }
    }

    // Un filo claro en modo oscuro: un cuadrito negro sobre la barra lateral
    // oscura (Apariencia, Isla) si no, se perdería.
    border.width: 1
    border.color: Theme.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)

    Icon {
        anchors.centerIn: parent
        icon: root.icon
        size: Math.round(root.size * root.iconScale)
        color: root.iconColor
        centerInk: true
        font.family: root.fontFamily
    }
}
