// ORGANISMO: el cuerpo de una sección de Ajustes. Se desplaza con la rueda,
// centra el contenido con un ancho máximo y aparece con un fundido corto.
//
// Es un Item que ENVUELVE al Flickable, no un Flickable directo: lo que se
// declara dentro de un Flickable va a su contenido y se desplaza con él. La
// barra de desplazamiento tiene que quedarse quieta, así que vive afuera.

import QtQuick
import qs.core.theme

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias content: column.data
    property alias spacing: column.spacing

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight + root.ui.px(48)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: column

            width: Math.min(flick.width - root.ui.px(48), root.ui.window.contentWidth)
            x: Math.round((flick.width - width) / 2)
            y: root.ui.px(16)
            spacing: root.ui.px(18)
        }
    }

    // Barra fina como las de macOS: solo se ve mientras te desplazas.
    Rectangle {
        visible: flick.contentHeight > flick.height
        x: root.width - width - root.ui.px(3)
        y: flick.visibleArea.yPosition * flick.height
        width: root.ui.px(6)
        height: Math.max(root.ui.px(24), flick.visibleArea.heightRatio * flick.height)
        radius: root.ui.px(3)
        color: Theme.window.textMuted
        opacity: flick.moving ? 0.55 : 0

        Behavior on opacity {
            NumberAnimation { duration: flick.moving ? 80 : 600 }
        }
    }

    opacity: 0
    Component.onCompleted: appear.start()

    NumberAnimation {
        id: appear
        target: root
        property: "opacity"
        to: 1
        duration: 160
        easing.type: Easing.OutCubic
    }
}
