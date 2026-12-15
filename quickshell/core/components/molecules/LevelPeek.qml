// MOLÉCULA: un nivel en la isla plegada, como el "sneak peek" de Boring
// Notch: el ícono a la izquierda, la barra al centro y el valor a la derecha.
// Lo usan el volumen y el brillo, que son gemelos.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string glyph: ""
    property real value: 0      // de 0 a 1
    property string label: ""

    Icon {
        id: glyphIcon

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter

        width: root.ui.px(18)
        icon: root.glyph
        size: root.ui.px(14)
        color: Theme.island.fg
    }

    Label {
        id: readout

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter

        width: Math.max(readout.implicitWidth, root.ui.px(40))
        horizontalAlignment: Text.AlignRight

        text: root.label
        color: Theme.island.fg
        font.pixelSize: root.ui.text(12)
    }

    Rectangle {
        anchors.left: glyphIcon.right
        anchors.leftMargin: root.ui.px(10)
        anchors.right: readout.left
        anchors.rightMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter

        height: root.ui.px(4)
        radius: height / 2
        color: Theme.island.track

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.value))
            height: parent.height
            radius: parent.radius
            color: Theme.island.fg

            Behavior on width {
                NumberAnimation {
                    duration: Theme.island.closeDuration
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
