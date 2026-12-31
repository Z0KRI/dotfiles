// ÁTOMO: el material de lo que flota solo, sin el marco detrás (las
// notificaciones y sus widgets): liquid glass, como los cajones.
//
// Igual que los cajones, el vidrio sale de uno de dos lados (ver
// domain/desktop/Glass.qml):
//
//   liveGlass   el compositor (hyprglass) pone el vidrio EN VIVO debajo de
//               todo lo que no es transparente en la capa del marco, con su
//               canto de lente. Aquí solo va el negro encima, más ligero
//               que en los cajones para que el vidrio se vea.
//   glassSource una FOTO de la pantalla (la que toma el marco al abrir).
//               El shader floatingglass.frag la dobla en las cuatro orillas
//               y le pone el negro encima. La foto no se mueve: si cambia
//               lo de atrás, se ve al volver a abrir.
//
// Sin ninguno de los dos (o si el shader no está compilado), el negro del
// marco que se aclara hacia abajo, sin vidrio. Y con Liquid Glass apagado
// (Theme.solidPanels), negro entero.
//
// Sin contorno blanco ni aspecto lechoso: la orilla se nota por cómo dobla.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Con el ratón encima: un velo claro, como los mosaicos.
    property bool lit: false

    // De dónde sale el vidrio (ver arriba). Quien lo usa lo pasa.
    property bool liveGlass: false
    property var glassSource: null

    readonly property color ink: Theme.frame.fill

    // ¿Se dibuja con la foto? Solo si hay foto y el shader cargó.
    readonly property bool solid: Theme.solidPanels
    readonly property bool photoGlass: !root.solid && !root.liveGlass && root.glassSource !== null
                                       && glass.status === ShaderEffect.Compiled

    // Arriba y abajo: cuánto negro hay encima del vidrio.
    readonly property real topAlpha: root.liveGlass ? Theme.glass.floatingLiveTop : 1
    readonly property real bottomAlpha: root.solid ? 1
                                        : root.liveGlass ? Theme.glass.floatingLiveBottom
                                                         : Theme.glass.floatingFade

    gradient: Gradient {
        GradientStop {
            position: 0
            color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, root.photoGlass ? 0 : root.topAlpha)
        }
        GradientStop {
            position: root.liveGlass ? 0 : Theme.glass.floatingSolidUntil
            color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, root.photoGlass ? 0 : root.topAlpha)
        }
        GradientStop {
            position: 1
            color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, root.photoGlass ? 0 : root.bottomAlpha)
        }
    }

    // ── El vidrio sobre la foto ──
    //
    // El shader necesita saber dónde está la pieza en la pantalla, y la
    // pieza se mueve (entra deslizándose, las pilas se despliegan, la lista
    // se desplaza) sin que sus propios x/y cambien. Así que, mientras se ve,
    // se pregunta en cada fotograma y solo se actualiza si cambió.
    property point screenOrigin: Qt.point(0, 0)

    FrameAnimation {
        running: root.glassSource !== null && !root.liveGlass && !root.solid && root.visible
        onTriggered: {
            const at = root.mapToItem(null, 0, 0);
            if (at.x !== root.screenOrigin.x || at.y !== root.screenOrigin.y)
                root.screenOrigin = at;
        }
    }

    ShaderEffect {
        id: glass

        anchors.fill: parent
        visible: root.photoGlass

        // Uniformes del shader (los nombres tienen que coincidir).
        readonly property var source: root.glassSource
        readonly property size boxSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        readonly property point boxOrigin: root.screenOrigin
        readonly property size screenSize: Qt.size(Math.max(1, Screen.width), Math.max(1, Screen.height))
        readonly property real corner: root.radius
        readonly property real bevel: Math.min(Theme.glass.floatingBevel, Math.min(root.width, root.height) * 0.4)
        readonly property real refraction: Theme.glass.floatingRefraction
        readonly property real aberration: Theme.glass.glassAberration
        readonly property real saturation: Theme.glass.glassSaturation
        readonly property real magnify: Theme.glass.glassMagnify
        readonly property real darkTop: Theme.glass.floatingPhotoTop
        readonly property real darkBottom: Theme.glass.floatingPhotoBottom

        fragmentShader: Qt.resolvedUrl("../../shaders/floatingglass.frag.qsb")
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
