// ÁTOMO: el material de lo que flota solo, sin el marco detrás (las
// notificaciones y sus widgets).
//
// Es el mismo material de los cajones: negro del marco arriba que se va
// aclarando hacia abajo, sin contorno blanco ni aspecto lechoso. Con
// hyprglass el vidrio en vivo queda debajo (la capa del marco tiene vidrio
// donde no es transparente) y se asoma por la parte clara, con su canto de
// lente en la orilla. Sin él, se ve lo de atrás oscurecido.
//
// No baja tanto como un cajón (que llega casi a transparente): aquí hay
// texto hasta abajo, y debajo puede haber una ventana blanca.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Con el ratón encima: un velo claro, como los mosaicos.
    property bool lit: false

    readonly property color ink: Theme.frame.fill

    gradient: Gradient {
        GradientStop { position: 0; color: root.ink }
        GradientStop { position: Theme.glass.floatingSolidUntil; color: root.ink }
        GradientStop {
            position: 1
            color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, Theme.glass.floatingFade)
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.glass.hover
        opacity: root.lit ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 120 }
        }
    }
}
