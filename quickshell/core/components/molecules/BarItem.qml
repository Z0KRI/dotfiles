// MOLÉCULA: botón de la barra. Círculo si solo lleva un ícono,
// cápsula si lleva texto. Estados: normal, hover y activo.
// Va sobre el negro del marco: los dos estados son luz blanca encima.
// Usa handlers (no MouseArea) para convivir con el detector de la barra.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Surface {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias content: row.data

    // Los elementos que solo informan pueden apagarlo.
    property bool interactive: true

    // Seleccionado. Ej.: la lupa mientras el launcher está abierto, o el
    // ícono del Centro de control con su cajón abierto.
    property bool active: false

    // Hacia afuera, por si algo lo necesita (tooltips más adelante).
    readonly property bool hovered: hover.hovered

    signal clicked()

    // Rueda del mouse: +1 hacia arriba, -1 hacia abajo.
    signal scrolled(int steps)

    implicitHeight: root.ui.glass.itemSize
    // Nunca más angosto que alto: con un ícono es círculo; con texto, cápsula.
    // El aire de los lados es poco a propósito: entre dos botones ya está el
    // hueco de la pestaña, y con más la barra se veía desparramada.
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + root.ui.glass.itemPadding * 2)
    radius: height / 2

    // Prioridad: activo gana a hover. "Apagado" es alfa 0 del mismo color.
    color: {
        if (root.active)
            return Theme.frame.active;

        if (root.interactive && hover.hovered)
            return Theme.frame.hover;

        return Qt.alpha(Theme.frame.hover, 0);
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.motion.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.motion.spring
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.ui.glass.itemSpacing
    }

    HoverHandler {
        id: hover
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        enabled: root.interactive
        onTapped: root.clicked()
    }

    WheelHandler {
        // No modifica nada por su cuenta: solo avisa.
        target: null
        enabled: root.interactive

        onWheel: event => {
            const delta = event.angleDelta.y;
            if (delta !== 0)
                root.scrolled(delta > 0 ? 1 : -1);
        }
    }
}