import QtQuick
import qs.core.theme

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // En una lista vertical, ocupa todo el ancho por defecto.
    width: parent ? parent.width : implicitWidth
    implicitHeight: root.ui.px(9)   // 4 de aire + 1 de línea + 4 de aire

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.ui.spacing.sm
        anchors.rightMargin: root.ui.spacing.sm
        anchors.verticalCenter: parent.verticalCenter

        height: 1
        color: Theme.glass.border
    }
}