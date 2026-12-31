// TEMPLATE: un cajón que sale del borde de abajo del marco y se queda con el
// teclado (Spotlight, el portapapeles).
//
// Es una ventana de capa que cubre la pantalla (un clic afuera avisa con
// `dismissed`) y dibuja el cajón: una figura negra que crece desde el borde
// con el mismo rebote que la isla y los cajones del marco. Lo de adentro lo
// pone quien la usa.
//
// ── ¿Por qué no es parte del marco? ──────────────────────────────────────
//
// Por el teclado. El marco nunca se queda con él más de lo necesario, y
// Spotlight lo necesita entero mientras está abierto. Así que el cajón es su
// propia ventana, encima del marco y del mismo negro, y se mete `overlap` px
// en él para que no quede costura (igual que la isla cuelga de arriba).
//
// ── Vivir mientras se cierra ─────────────────────────────────────────────
//
// La ventana existe siempre, pero solo está mapeada (visible, con búferes)
// mientras está abierta o terminando de cerrarse: `present`. Sin eso, al
// cerrar desaparecería de golpe en vez de volver a meterse en el marco.
// Quien la usa crea su contenido solo mientras `present` (un Loader).
//
// Dos formas (ver DrawerShape):
//   attach: "bottom"   al centro del borde de abajo
//   attach: "corner"   en la esquina de abajo a la derecha
//
// Con `dim`, la pantalla de atrás se oscurece mientras está abierto (Mission
// Control, para que las tarjetas resalten). Con vidrio también: el vidrio
// con foto se oscurece igual (`shade`) y, con hyprglass, la capa lleva un
// umbral más alto para que el oscurecido no cuente como vidrio (glass.lua).
//
// ── Vidrio líquido (`glass`) ─────────────────────────────────────────────
//
// Como el Centro de control, pero al revés: el cajón es negro pegado al
// marco (abajo) y hacia arriba se vuelve vidrio. Lo usan el portapapeles
// ("corner"), Spotlight, Mission Control y los fondos ("bottom"). Dos formas
// de dibujarlo,
// igual que en FrameWindow:
//   liveGlass: true    el compositor (hyprglass) pone el vidrio en vivo
//                      debajo; aquí solo se aclara el negro.
//   liveGlass: false   se toma una foto de la pantalla al abrir
//                      (`captureScreen`) y LiquidGlass la dobla encima.

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core.theme
import qs.core.components.atoms

PanelWindow {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml). Sin
    // `screen` puesto, el compositor la abre en el monitor enfocado: quien la
    // usa le pasa las medidas de ese monitor (Theme.metricsFor).
    property Metrics ui: Theme.metrics(root.screen ? root.screen.width : 0)

    default property alias content: holder.data

    property string namespace: "z0-drawer"
    property string attach: "bottom"

    property bool open: false

    // El cuerpo abierto, sin alas: lo que mide el contenido.
    property real bodyWidth: 0
    property real bodyHeight: 0

    // "bottom": el ancho del que parte al crecer (un tope, como la isla).
    property real closedWidth: 0

    // Dónde está el borde del marco: su grosor abajo y, a la derecha, lo que
    // haya (el marco y, si está abierto, el panel de notificaciones).
    property real bottomInset: 0
    property real rightInset: 0

    // Cuánto se oscurece lo de atrás con el cajón abierto (0 = nada).
    property real dim: 0

    // Vidrio líquido (ver arriba). `captureScreen` es el ShellScreen del que
    // se toma la foto: el monitor donde sale el cajón.
    property bool glass: false
    property bool liveGlass: false
    property var captureScreen: root.screen

    // Con Liquid Glass apagado (Theme.solidPanels) el cajón es negro entero:
    // ni foto, ni máscara, ni capa aparte.
    readonly property bool glassOn: root.glass && !Theme.solidPanels

    signal dismissed()

    property real progress: root.open ? 1 : 0

    Behavior on progress {
        NumberAnimation {
            duration: root.open ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.open ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    readonly property bool present: root.open || root.progress > 0.002

    // La foto se toma al empezar a abrir, con el cajón todavía metido (si se
    // reabre a medio cerrar, se queda la anterior: la nueva lo traería
    // adentro).
    onOpenChanged: {
        if (root.open && root.glassOn && !root.liveGlass && root.progress < 0.05)
            backdropLoader.item?.shot.captureFrame();
    }

    // Si el marco cambia de grosor (pantalla completa) o el panel de
    // notificaciones se abre con el cajón abierto, el cajón se recorre.
    property real shownBottom: root.bottomInset
    property real shownRight: root.rightInset

    Behavior on shownBottom {
        NumberAnimation { duration: Theme.frame.slideDuration; easing.type: Easing.OutCubic }
    }

    Behavior on shownRight {
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    // El alto del contenido también cambia con el cajón abierto (llegan
    // resultados): eso se anima aparte, más rápido y sin rebote.
    property real shownHeight: root.bodyHeight

    Behavior on shownHeight {
        enabled: root.progress >= 0.99
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // El cuerpo ahora mismo.
    readonly property real bodyW: root.attach === "corner"
        ? root.bodyWidth * root.progress
        : root.closedWidth + (root.bodyWidth - root.closedWidth) * root.progress
    readonly property real bodyH: Math.max(0, root.shownHeight * root.progress)

    readonly property real bodyX: root.attach === "corner"
        ? root.width - root.shownRight - root.bodyW
        : (root.width - root.bodyW) / 2
    readonly property real bodyY: root.height - root.shownBottom - root.bodyH

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: root.present
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: root.namespace
    WlrLayershell.layer: WlrLayer.Overlay

    // El teclado entero mientras está abierto; cerrándose, ya no: lo que
    // escribas va a tu ventana aunque el cajón todavía se esté metiendo.
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Abierto, toda la pantalla recibe el ratón (un clic afuera cierra);
    // cerrándose, nada: los clics ya pasan a tus ventanas.
    mask: Region {
        width: root.open ? root.width : 0
        height: root.open ? root.height : 0
    }

    Rectangle {
        anchors.fill: parent
        visible: root.dim > 0
        color: "black"
        opacity: root.dim * Math.max(0, Math.min(1, root.progress))
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: root.dismissed()
    }

    // ── Lo que hay detrás, para el vidrio con foto ──
    //
    // Una sola foto del monitor (en vivo se capturaría a sí misma), un poco
    // desenfocada y vuelta textura. Solo existe si hace falta: sin vidrio
    // (Mission Control) o con hyprglass no se crea nada.
    Loader {
        id: backdropLoader

        anchors.fill: parent
        active: root.glassOn && !root.liveGlass

        sourceComponent: Item {
            property alias shot: backdropShot
            property alias texture: backdropTexture

            ScreencopyView {
                id: backdropShot

                anchors.fill: parent
                visible: false
                captureSource: root.captureScreen
                live: false
            }

            MultiEffect {
                id: backdropBlur

                anchors.fill: parent
                source: backdropShot
                blurEnabled: true
                blur: Theme.glass.glassBlur
                blurMax: Theme.glass.glassBlurMax
                saturation: 0
            }

            ShaderEffectSource {
                id: backdropTexture

                sourceItem: backdropBlur
                hideSource: true
                width: 0
                height: 0
            }
        }
    }

    DrawerShape {
        id: shape

        attach: root.attach
        bodyWidth: root.bodyW
        bodyHeight: root.bodyH
        wing: root.ui.frame.wing
        corner: root.ui.frame.bottomCorner
        overlap: root.ui.frame.overlap
        fill: Theme.frame.fill

        // El cuerpo cae en (bodyX, bodyY); las alas, a sus lados.
        x: root.bodyX - shape.bodyX
        y: root.bodyY - shape.bodyY

        // Con vidrio, el negro del cuerpo se aclara hacia arriba (la
        // máscara, abajo). Umbral 0.5 y 1: el degradado se respeta (con 0 y
        // 0 pasaría entero; ver FrameWindow).
        layer.enabled: root.glassOn
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: glassMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    // La máscara del vidrio (no se ve): del tamaño de la figura y en su
    // lugar. Blanco = negro del marco; menos opaco = más vidrio. Las alas y
    // la costura se quedan negras; el cuerpo, opaco abajo hasta
    // `glassSolidUntil` de su altura y de ahí vidrio hacia la orilla de
    // arriba. Son piezas que no se enciman: encimadas, el blanco de abajo
    // taparía el degradado.
    Item {
        id: glassMask

        readonly property real bx: shape.bodyX
        readonly property real by: shape.bodyY
        readonly property real bw: root.bodyW
        readonly property real bh: root.bodyH

        x: shape.x
        y: shape.y
        width: shape.width
        height: shape.height
        visible: false
        layer.enabled: root.glassOn

        // Arriba del cuerpo (el ala de arriba).
        Rectangle {
            width: parent.width
            height: glassMask.by
            color: "white"
        }

        // Abajo del cuerpo (la costura con el marco).
        Rectangle {
            y: glassMask.by + glassMask.bh
            width: parent.width
            height: Math.max(0, parent.height - y)
            color: "white"
        }

        // A la izquierda (el ala de abajo) y a la derecha (la costura).
        Rectangle {
            y: glassMask.by
            width: glassMask.bx
            height: glassMask.bh
            color: "white"
        }

        Rectangle {
            x: glassMask.bx + glassMask.bw
            y: glassMask.by
            width: Math.max(0, parent.width - x)
            height: glassMask.bh
            color: "white"
        }

        Rectangle {
            id: glassBody

            x: glassMask.bx
            y: glassMask.by
            width: glassMask.bw
            height: glassMask.bh

            readonly property real solid: Theme.glass.glassSolidUntil
            // Con hyprglass el vidrio va debajo y solo aparece donde la capa
            // tiene algo visible: la orilla no puede quedar vacía.
            readonly property real edge: root.liveGlass ? Theme.glass.glassLiveEdgeAlpha
                                                        : Theme.glass.glassEdgeAlpha

            // Las mismas paradas que el Centro de control, de abajo hacia
            // arriba.
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, glassBody.edge) }
                GradientStop { position: 1 - glassBody.solid; color: "white" }
                GradientStop { position: 1.0; color: "white" }
            }
        }
    }

    // ── El vidrio con foto ──
    //
    // Encima del negro y debajo del contenido, del tamaño del cuerpo tal
    // como va en la animación. Solo aparece cuando ya hay foto.
    LiquidGlass {
        x: root.bodyX
        y: root.bodyY
        width: root.bodyW
        height: root.bodyH

        visible: backdropLoader.item !== null && backdropLoader.item.shot.hasContent
                 && width > 1 && height > 1

        fromBottom: true
        // Al centro (Spotlight): libre a los dos lados.
        bothSides: root.attach === "bottom"
        // Lo mismo que se oscurece lo de atrás (ver `dim`).
        shade: root.dim * Math.max(0, Math.min(1, root.progress))
        backdrop: backdropLoader.item ? backdropLoader.item.texture : null
        screenOrigin: Qt.point(root.bodyX, root.bodyY)
        screenSize: Qt.size(root.width, root.height)
        // Las esquinas de arriba, que se achican igual que las de la figura
        // mientras el cajón es chico (FramePath.cornerDrawer y bottomDrawer:
        // en la esquina cuenta el lado más corto; al centro, solo el alto).
        cornerRadius: root.ui.frame.bottomCorner
                      * Math.min(1, (root.attach === "corner" ? Math.min(root.bodyW, root.bodyH) : root.bodyH)
                                    / Math.max(1, root.ui.frame.wing + root.ui.frame.bottomCorner))
    }

    // El área del cuerpo, tal como va en la animación, y recortada: el
    // contenido está donde va a quedar y el cajón lo va destapando al crecer
    // desde abajo.
    Item {
        x: root.bodyX
        y: root.bodyY
        width: root.bodyW
        height: root.bodyH
        clip: true

        // Un clic dentro del cajón no es un clic afuera.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Item {
            id: holder

            width: root.bodyWidth
            height: root.bodyHeight
            x: root.attach === "corner" ? parent.width - width : (parent.width - width) / 2
            y: parent.height - height + 10 * (1 - opacity)

            opacity: Math.max(0, Math.min(1, (root.progress - 0.55) / 0.4))
        }
    }
}
