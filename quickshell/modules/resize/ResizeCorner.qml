// Una esquina de una ventana flotante: la zona que agarra el cursor y el
// arco que aparece al acercarse.
//
// Se coloca centrada en la esquina (un poco por fuera de la ventana y un
// poco por dentro, ver Theme.resize). No hace las cuentas del tamaño: avisa
// dónde empezó, por dónde va y cuándo soltaste, en coordenadas de la ventana
// de la shell, y WindowResize redimensiona.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Qué esquina.
    property bool right: false
    property bool bottom: false

    // La esquina de la caja de la ventana, en coordenadas del padre.
    property real cornerX: 0
    property real cornerY: 0

    // Esta esquina se está arrastrando (el arco se queda, más grueso).
    property bool dragging: false

    signal dragStarted(point at)
    signal dragMoved(point at)
    signal dragEnded()

    readonly property int outside: Theme.resize.grabOutside
    readonly property int inside: Theme.resize.grabInside

    x: root.right ? root.cornerX - root.inside : root.cornerX - root.outside
    y: root.bottom ? root.cornerY - root.inside : root.cornerY - root.outside
    width: root.inside + root.outside
    height: root.inside + root.outside

    // Se ve al acercarse y mientras arrastras.
    readonly property bool lit: grab.containsMouse || root.dragging

    property real shown: root.lit ? 1 : 0

    Behavior on shown {
        NumberAnimation {
            duration: Theme.resize.fadeDuration
            easing.type: Easing.OutCubic
        }
    }

    CornerArc {
        x: root.right ? root.inside : root.outside
        y: root.bottom ? root.inside : root.outside

        right: root.right
        bottom: root.bottom
        radius: Theme.resize.windowRounding
        gap: Theme.resize.gap
        reach: Theme.resize.reach
        progress: 0.3 + 0.7 * root.shown
        stroke: root.dragging ? Theme.resize.strokeDragging : Theme.resize.stroke
        color: Theme.resize.color
        opacity: root.shown
        visible: root.shown > 0.01

        Behavior on stroke {
            NumberAnimation { duration: Theme.resize.fadeDuration }
        }
    }

    MouseArea {
        id: grab

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        preventStealing: true

        // ↖↘ o ↗↙, según la esquina.
        cursorShape: root.right === root.bottom ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor

        onPressed: mouse => root.dragStarted(grab.mapToItem(null, mouse.x, mouse.y))
        onPositionChanged: mouse => {
            if (grab.pressed)
                root.dragMoved(grab.mapToItem(null, mouse.x, mouse.y));
        }
        onReleased: root.dragEnded()
        onCanceled: root.dragEnded()
    }
}
