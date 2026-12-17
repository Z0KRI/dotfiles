// ORGANISMO: mosaico del Centro de control: vidrio redondeado.
// Su tamaño lo pone quien lo usa (la cuadrícula); el contenido también.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Surface {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias content: holder.data
    property int padding: root.ui.px(14)

    radius: root.ui.glass.tileRadius
    color: Theme.glass.tile
    border.width: 1
    border.color: Theme.glass.border

    Item {
        id: holder
        anchors.fill: parent
        anchors.margins: root.padding
    }
}