// ÁTOMO: vidrio líquido para un cajón pegado al marco: uno que cuelga de
// arriba a la derecha (el Centro de control); con `fromBottom`, uno que sale
// de abajo (el portapapeles); con `fromLeft`, uno que cuelga de arriba a la
// izquierda (el menú de la app). Con `bothSides`, uno al centro de su borde,
// libre a los dos lados (Spotlight, de abajo; la isla, de arriba). Con
// `fromSide`, uno que sale del borde izquierdo (el menú de Arch).
//
// Una ventana de Wayland no ve lo que tiene detrás, así que el vidrio
// necesita que le den una FOTO de la pantalla (`backdrop`: una textura del
// tamaño de toda la pantalla, por ejemplo una ShaderEffectSource de un
// ScreencopyView). Con ella el shader dibuja, dentro del cajón, lo de atrás
// doblado en la orilla como por una lente, y lo funde con el negro del lado
// pegado al marco.
// Ver shaders/liquidglass.frag.
//
// Se pone encima del cajón, del mismo tamaño y en el mismo lugar. Solo
// dibuja; quién captura la foto y cuándo lo decide quien lo usa.

import QtQuick
import qs.core.theme

ShaderEffect {
    id: root

    // La foto de toda la pantalla (cualquier fuente de textura).
    property var backdrop
    // Dónde está este cajón en esa pantalla, en px.
    property point screenOrigin: Qt.point(0, 0)
    property size screenSize: Qt.size(1, 1)
    // Radio de la esquina libre (abajo a la izquierda; con fromBottom,
    // arriba a la izquierda; con fromLeft, abajo a la derecha). Con
    // bothSides o fromSide son dos esquinas, las dos con este radio.
    property real cornerRadius: 0
    // El cajón sale de abajo: el negro va abajo y el vidrio hacia arriba.
    property bool fromBottom: false
    // El cajón está pegado a la izquierda: la orilla libre es la derecha.
    property bool fromLeft: false
    // Al centro de su borde: las dos esquinas de la orilla libre redondas.
    property bool bothSides: false
    // Pegado al borde IZQUIERDO de la pantalla (no arriba ni abajo): el negro
    // va de ese borde hacia la derecha. Libre arriba y abajo.
    property bool fromSide: false
    // Cuánto se oscurece el vidrio entero (0 = nada). Para un cajón que
    // oscurece la pantalla de atrás (Mission Control): la foto no lo trae.
    property real shade: 0

    // Uniformes del shader (los nombres tienen que coincidir).
    readonly property var source: root.backdrop
    readonly property size boxSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
    readonly property point boxOrigin: root.screenOrigin
    readonly property real corner: Math.min(root.cornerRadius,
                                            (root.bothSides || root.fromSide) ? Math.min(root.width, root.height) / 2
                                                                               : Math.min(root.width, root.height))
    readonly property real bevel: Theme.glass.glassBevel
    readonly property real refraction: Theme.glass.glassRefraction
    readonly property real aberration: Theme.glass.glassAberration
    readonly property real saturation: Theme.glass.glassSaturation
    readonly property real magnify: Theme.glass.glassMagnify
    readonly property real solidUntil: Theme.glass.glassSolidUntil
    readonly property real edgeAlpha: Theme.glass.glassEdgeAlpha
    readonly property real flip: root.fromBottom ? 1 : 0
    readonly property real mirror: root.fromLeft ? 1 : 0
    readonly property real both: (root.bothSides || root.fromSide) ? 1 : 0
    readonly property real swapAxes: root.fromSide ? 1 : 0
    // (`shade` ya es el uniforme del mismo nombre.)

    fragmentShader: Qt.resolvedUrl("../../shaders/liquidglass.frag.qsb")
}
