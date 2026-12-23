// ÁTOMO: la barra de avance de macOS: un riel fino que se llena con el color
// de acento. `value` va de 0 a 1.
//
// El relleno se desliza hasta el valor nuevo en vez de saltar: los avances
// suelen llegar a golpes (10 %, 45 %, 60 %).

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property real value: 0

    implicitWidth: root.ui.px(200)
    implicitHeight: root.ui.px(6)
    radius: height / 2
    color: Theme.window.control

    Rectangle {
        height: parent.height
        radius: parent.radius
        color: Theme.colors.accent

        // Vacía no se ve; con algo, nunca más angosta que su propio redondeo.
        visible: root.value > 0
        width: Math.max(height, parent.width * Math.max(0, Math.min(1, root.value)))

        Behavior on width {
            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
        }
    }
}
