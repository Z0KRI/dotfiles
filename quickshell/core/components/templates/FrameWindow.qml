// TEMPLATE: el marco de una pantalla.
//
// Una ventana de capa del tamaño del monitor que dibuja UNA figura negra:
// un marco delgado alrededor de todo, dos pestañas que bajan del borde de
// arriba (una en cada esquina), tres cajones que salen del marco (uno crece
// desde cada pestaña y otro sale del borde izquierdo, a media pantalla) y un
// panel lateral: el borde derecho, que engorda de arriba abajo (las
// notificaciones).
//
// No sabe qué lleva cada pestaña, cajón o panel: eso lo pone quien lo usa
// (modules/bar/BarFrame.qml) en seis huecos. El template los mide, dibuja
// la figura alrededor y la anima. Igual que hacía BarWindow, así core no
// depende de ningún dominio.
//
// ── ¿Por qué una ventana del tamaño de la pantalla? ──────────────────────
//
// Porque la figura es una sola: el ala de una pestaña es parte del mismo
// trazo que el marco. Repartida en varias ventanas, cada una con su pedazo,
// habría que cambiar el tamaño de alguna (una superficie de Wayland) a media
// animación cada vez que se abre un cajón. El precio es un búfer de pantalla
// completa por monitor; casi todo transparente y quieto, así que Hyprland no
// lo vuelve a componer mientras no cambie nada. Lo que NO es pantalla
// completa es lo que recibe el ratón: ver `mask`.
//
// Esta ventana NO aparta ventanas (anclada a los cuatro bordes no puede):
// eso lo hacen cuatro EdgeReserve, una por borde.

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core.theme
import qs.core.components.atoms

PanelWindow {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(root.screen ? root.screen.width : 0)

    // ── Los seis huecos ───────────────────────────────────────────────
    property alias leftTab: leftHolder.data
    property alias rightTab: rightHolder.data
    property alias leftPanel: leftPanelHolder.data
    property alias rightPanel: rightPanelHolder.data
    property alias sidePanel: sidePanelHolder.data
    property alias notificationPanel: notificationHolder.data

    // Lo que mide cada cajón ya con su aire. Quien lo usa lo lee de su
    // contenido; 0 = no hay nada que enseñar.
    property real leftPanelWidth: 0
    property real leftPanelHeight: 0
    property real rightPanelWidth: 0
    property real rightPanelHeight: 0
    property real sidePanelWidth: 0
    property real sidePanelHeight: 0

    // Los cajones de las pestañas. Uno a la vez: el marco no lo impide, lo
    // decide quien lo usa.
    property bool leftPanelOpen: false
    property bool rightPanelOpen: false
    // El vidrio de los cajones de las pestañas lo dibuja el compositor (hyprglass), en
    // vivo y debajo de la ventana. Si no, la ventana lo dibuja sola sobre una
    // foto de la pantalla (LiquidGlass).
    property bool liveGlass: false
    // ¿Se dibuja sobre la foto? Ni con hyprglass ni con Liquid Glass apagado
    // (Theme.solidPanels: negro entero, sin foto).
    readonly property bool photoGlass: !root.liveGlass && !Theme.solidPanels
    property bool sidePanelOpen: false

    // Las notificaciones. NO son un panel del marco: flotan encima de tus
    // ventanas, como en macOS, sin negro detrás y sin quitarles espacio. No
    // es modal: un clic afuera no lo cierra; se cierra desde el reloj.
    property bool notificationsOpen: false
    property real notificationsWidth: root.ui.frame.notificationsWidth

    // Hasta dónde llega lo que se ve (desde arriba del hueco, bajo la
    // pestaña). Solo eso recibe el ratón: el aire de debajo es transparente
    // y los clics pasan a la ventana de abajo.
    property real notificationsHeight: 0

    // Lo que hay que dejar libre abajo (el portapapeles, que sale de la
    // esquina de abajo a la derecha): las notificaciones no bajan de ahí y
    // se desplazan.
    property real notificationsBottomInset: 0

    // La foto de lo de atrás, ya desenfocada, para el vidrio de lo que flota
    // (FloatingSurface). Nula mientras no hay foto, o con hyprglass.
    readonly property var glassBackdrop: root.photoGlass && backdropShot.hasContent ? backdropTexture : null

    // ¿El cursor está sobre la franja de arriba o sus pestañas? Quien usa el
    // marco puede adelantarse a un clic (la barra pide el impulso con esto).
    readonly property bool barHovered: topHover.hovered

    // ── Mecanismos (los de la barra de antes, más el marco) ───────────
    property bool framed: true            // marco visible: no en pantalla completa
    property bool autoHide: false         // las pestañas se esconden en la franja
    property bool aboveFullscreen: false  // capa overlay, encima de la pantalla completa
    property bool solid: false            // destapada, la franja de arriba es de lado a lado

    // Mientras sea true, las pestañas no se esconden.
    property bool keepRevealed: false

    property int hideDelay: 400
    property bool revealed: !root.autoHide

    // Algo que vive en este mismo borde (la isla) puede pedirle al marco que
    // no se quede con el ratón dentro de un rectángulo, en coordenadas de la
    // pantalla. Qt.rect(0, 0, 0, 0) = sin hueco.
    property rect cutout: Qt.rect(0, 0, 0, 0)

    // Hay un cajón abierto: el ratón y el teclado son del marco hasta que se
    // cierre, como un menú de macOS.
    readonly property bool modal: root.leftPanelOpen || root.rightPanelOpen || root.sidePanelOpen

    // Un clic fuera de los cajones y las pestañas, o Escape. Quien lo usa
    // decide qué cerrar.
    signal dismissed()

    // Un cajón sigue en pantalla mientras se cierra: quien lo usa no debe
    // destruir su contenido hasta que esto sea false.
    readonly property bool leftPanelPresent: root.leftPanelOpen || root.leftProgress > 0.002
    readonly property bool rightPanelPresent: root.rightPanelOpen || root.rightProgress > 0.002
    readonly property bool sidePanelPresent: root.sidePanelOpen || root.sideProgress > 0.002
    readonly property bool notificationsPresent: root.notificationsOpen || root.notifProgress > 0.002

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "z0-frame"
    WlrLayershell.layer: root.aboveFullscreen ? WlrLayer.Overlay : WlrLayer.Top

    // Exclusive solo con un cajón abierto: Escape llega aquí y no a tu app.
    // Con el panel de notificaciones, OnDemand: el teclado es del marco solo
    // si haces clic en él (para escribir una respuesta); mientras no, sigue
    // en tu ventana. Cerrado, None: el marco nunca te quita el teclado.
    WlrLayershell.keyboardFocus: root.modal ? WlrKeyboardFocus.Exclusive
                               : root.notificationsOpen ? WlrKeyboardFocus.OnDemand
                               : WlrKeyboardFocus.None

    // ── Lo que se anima ───────────────────────────────────────────────
    //
    // Siete números de 0 a 1, como en el lienzo. La figura se calcula
    // mezclando lo cerrado con lo abierto (lerp) según cada uno, así una sola
    // animación mueve a la vez el ancho, el alto, las alas y las esquinas.
    //
    // Los cajones usan los dos muelles de la isla: abrir con OutBack (rebasa
    // un poco: el número pasa de 1 y la figura se estira un pelo más de la
    // cuenta) y cerrar con OutCubic (no rebasa).
    property real frameProgress: root.framed ? 1 : 0
    property real tabsProgress: root.revealed ? 1 : 0
    property real solidProgress: root.solid ? 1 : 0
    property real leftProgress: root.leftPanelOpen ? 1 : 0
    property real rightProgress: root.rightPanelOpen ? 1 : 0
    property real sideProgress: root.sidePanelOpen ? 1 : 0
    property real notifProgress: root.notificationsOpen ? 1 : 0

    Behavior on frameProgress {
        NumberAnimation {
            duration: Theme.frame.slideDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on tabsProgress {
        NumberAnimation {
            duration: Theme.frame.slideDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on solidProgress {
        NumberAnimation {
            duration: Theme.motion.duration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on rightProgress {
        NumberAnimation {
            duration: root.rightPanelOpen ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.rightPanelOpen ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on leftProgress {
        NumberAnimation {
            duration: root.leftPanelOpen ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.leftPanelOpen ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    // La foto de lo que hay detrás, para el vidrio de los cajones de las
    // pestañas. Se toma al empezar a abrir uno, cuando todavía no está en
    // pantalla (si se reabre a medio cerrar, se queda la foto anterior: la
    // nueva saldría con el cajón adentro).
    onRightPanelOpenChanged: {
        if (root.rightPanelOpen && root.photoGlass && root.rightProgress < 0.05)
            backdropShot.captureFrame();
    }

    onLeftPanelOpenChanged: {
        if (root.leftPanelOpen && root.photoGlass && root.leftProgress < 0.05)
            backdropShot.captureFrame();
    }

    // El del lado (el menú de Arch) también lleva vidrio.
    onSidePanelOpenChanged: {
        if (root.sidePanelOpen && root.photoGlass && root.sideProgress < 0.05)
            backdropShot.captureFrame();
    }

    // Las notificaciones también: la foto se toma cuando todavía están
    // detrás del borde.
    onNotificationsOpenChanged: {
        if (root.notificationsOpen && root.photoGlass && root.notifProgress < 0.05)
            backdropShot.captureFrame();
    }

    Behavior on sideProgress {
        NumberAnimation {
            duration: root.sidePanelOpen ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.sidePanelOpen ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on notifProgress {
        NumberAnimation {
            duration: root.notificationsOpen ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.notificationsOpen ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    // El tamaño de un cajón ABIERTO también se anima: el Centro de control
    // cambia de alto al pasar a Wi-Fi, y el cajón derecho cambia de ancho al
    // ir del Centro de control al calendario. Mientras se abre, no: ahí el
    // crecimiento ya lo pone el progreso, y dos animaciones encima se notan.
    property real leftWidth: root.leftPanelWidth
    property real leftHeight: root.leftPanelHeight
    property real rightWidth: root.rightPanelWidth
    property real rightHeight: root.rightPanelHeight
    property real sideHeight: root.sidePanelHeight

    // El menú de la app cambia de alto al pasar a una de sus páginas.
    Behavior on leftWidth {
        enabled: root.leftProgress >= 0.99
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on leftHeight {
        enabled: root.leftProgress >= 0.99
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on rightWidth {
        enabled: root.rightProgress >= 0.99
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on rightHeight {
        enabled: root.rightProgress >= 0.99
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    Behavior on sideHeight {
        enabled: root.sideProgress >= 0.99
        NumberAnimation {
            duration: Theme.frame.openDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.frame.openOvershoot
        }
    }

    function lerp(a, b, t): real {
        return a + (b - a) * t;
    }

    // El contenido de un cajón entra cuando el cajón ya casi terminó de
    // abrirse (y se va en cuanto empieza a cerrarse). Sin esto, los botones
    // aparecerían enteros dentro de una figura que todavía está creciendo.
    function contentOpacity(progress): real {
        return Math.max(0, Math.min(1, (progress - 0.55) / 0.4));
    }

    // ── La geometría, animada ─────────────────────────────────────────
    readonly property real pad: root.ui.frame.tabPadding
    readonly property real barHeight: root.ui.glass.barHeight

    // Grosor del marco: lados, abajo y la franja de arriba.
    readonly property real thickness: root.ui.frame.thickness * root.frameProgress

    // Hasta dónde bajan las pestañas: el marco más la barra.
    readonly property real tabDepth: root.thickness + root.barHeight * root.tabsProgress

    // La franja de arriba. Sólida, baja con las pestañas y se vuelve una
    // barra de lado a lado: las alas se encogen solas (FramePath.fit) porque
    // ya no hay escalón entre la franja y la pestaña.
    readonly property real band: root.lerp(root.thickness, root.tabDepth, root.solidProgress)

    readonly property real leftTabWidth: leftHolder.width + root.pad * 2
    readonly property real rightTabWidth: rightHolder.width + root.pad * 2

    // Un cajón nunca es más angosto que su pestaña.
    readonly property real leftOpenWidth: Math.max(root.leftTabWidth, root.leftWidth)
    readonly property real rightOpenWidth: Math.max(root.rightTabWidth, root.rightWidth)

    // El cajón izquierdo es el espejo del derecho: la pestaña crece hacia la
    // derecha y hacia abajo.
    readonly property real leftEdge: root.thickness
                                     + root.lerp(root.leftTabWidth, root.leftOpenWidth, root.leftProgress)
    readonly property real leftDepth: root.tabDepth + root.leftHeight * root.leftProgress
    readonly property real rightEdge: root.width - root.thickness
                                      - root.lerp(root.rightTabWidth, root.rightOpenWidth, root.rightProgress)
    readonly property real rightDepth: root.tabDepth + root.rightHeight * root.rightProgress

    readonly property real sideTop: Math.round((root.height - root.sideHeight) / 2)
    readonly property real sideEdge: root.thickness + root.sidePanelWidth * root.sideProgress

    // Cuánto falta para que las notificaciones lleguen a su sitio: entran
    // desde detrás del borde derecho y, al cerrar, vuelven a él.
    readonly property real notifSlide: (root.notificationsWidth + root.ui.px(24)) * (1 - root.notifProgress)

    // ── La geometría de DESTINO, para el ratón ────────────────────────
    //
    // La región de entrada se calcula con dónde van a quedar las cosas y no
    // con la animación: si siguiera cada fotograma, Hyprland recibiría una
    // región nueva sesenta veces por segundo para nada.
    readonly property int sideTarget: root.framed ? root.ui.frame.thickness : 0
    readonly property int tabDepthTarget: root.sideTarget + root.ui.glass.barHeight
    readonly property int bandTarget: root.revealed && root.solid ? root.tabDepthTarget : root.sideTarget
    readonly property int notifTarget: root.notificationsOpen ? Math.ceil(root.notificationsWidth) : 0

    // ── El ratón ──────────────────────────────────────────────────────
    //
    // Solo estas zonas reciben el ratón; fuera de ellas los clics pasan a
    // las ventanas de abajo. Las regiones hijas se suman (Combine, el modo
    // por defecto) y la última resta el hueco de la isla.
    mask: Region {
        // Con un cajón abierto, la pantalla entera: un clic afuera lo cierra.
        Region {
            width: root.modal ? root.width : 0
            height: root.modal ? root.height : 0
        }

        // La franja de arriba. Escondida, al menos una tira para destaparla.
        Region {
            width: root.width
            height: root.revealed ? root.bandTarget
                                  : Math.max(root.sideTarget, root.ui.frame.revealStrip)
        }

        // Las dos pestañas.
        Region {
            width: root.revealed ? root.sideTarget + Math.ceil(root.leftTabWidth) : 0
            height: root.tabDepthTarget
        }

        Region {
            x: root.width - root.sideTarget - Math.ceil(root.rightTabWidth)
            width: root.revealed ? root.sideTarget + Math.ceil(root.rightTabWidth) : 0
            height: root.tabDepthTarget
        }

        // Las notificaciones: solo lo que se ve, de arriba hasta la última.
        Region {
            x: root.width - root.sideTarget - root.notifTarget
            width: root.notifTarget > 0 ? root.sideTarget + root.notifTarget : 0
            height: root.notifTarget > 0
                    ? Math.min(root.height, root.tabDepthTarget + Math.ceil(root.notificationsHeight))
                    : 0
        }

        // Los lados y abajo: lo que se ve, se toca.
        Region {
            width: root.sideTarget
            height: root.height
        }

        Region {
            x: root.width - root.sideTarget
            width: root.sideTarget
            height: root.height
        }

        Region {
            y: root.height - root.sideTarget
            width: root.width
            height: root.sideTarget
        }

        // El hueco de la isla: ella se queda con el ratón ahí, aunque las
        // dos ventanas estén en la misma capa (pantalla completa).
        Region {
            x: root.cutout.x
            y: root.cutout.y
            width: root.cutout.width
            height: root.cutout.height
            intersection: Intersection.Subtract
        }
    }

    // ── Esconderse y destaparse ───────────────────────────────────────
    readonly property bool holding: root.keepRevealed || root.modal || root.notificationsOpen

    onAutoHideChanged: {
        hideTimer.stop();
        root.revealed = !root.autoHide || root.holding;
    }

    // Al cerrarse lo que la mantenía visible, si el mouse ya no está
    // encima, empieza la cuenta para esconderse.
    onHoldingChanged: {
        if (root.holding) {
            hideTimer.stop();
            root.revealed = true;
        } else if (root.autoHide && !topHover.hovered) {
            hideTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: root.hideDelay
        onTriggered: {
            if (!root.holding)
                root.revealed = false;
        }
    }

    // Cuánto negro queda en la orilla de los cajones. Con hyprglass el vidrio
    // va debajo y solo aparece donde la capa tiene algo visible: la orilla no
    // puede quedar vacía.
    // Con Liquid Glass apagado, todo el negro: 1.
    readonly property real glassEdge: Theme.solidPanels ? 1
                                      : root.liveGlass ? Theme.glass.glassLiveEdgeAlpha
                                                       : Theme.glass.glassEdgeAlpha

    // Una pieza blanca de la máscara del vidrio (el rectángulo rx, ry, rw,
    // rh) con el hueco del cajón del lado: hasta cuatro rectángulos, arriba,
    // abajo, a la izquierda y a la derecha del hueco. Sin cajón (ancho 0),
    // las cuatro cubren el rectángulo entero.
    //
    // ¿Por qué no un recorte con MultiEffect (maskInverted)? Porque la
    // máscara no se ve (visible: false) y un efecto DENTRO de algo que no se
    // ve no se dibuja: se perdía el marco entero.
    component SolidCut: Item {
        id: cut

        property real rx: 0
        property real ry: 0
        property real rw: 0
        property real rh: 0

        // El hueco: el cuerpo del cajón del lado.
        readonly property real hx: root.thickness
        readonly property real hy: root.sideTop
        readonly property real hw: Math.max(0, root.sideEdge - root.thickness)
        readonly property real hh: root.sidePanelPresent ? root.sideHeight : 0

        readonly property real bottomEdge: cut.ry + cut.rh
        readonly property real bandTop: Math.min(Math.max(cut.hy, cut.ry), cut.bottomEdge)
        readonly property real bandBottom: Math.min(Math.max(cut.hy + cut.hh, cut.ry), cut.bottomEdge)
        readonly property real holeLeft: Math.min(Math.max(cut.hx, cut.rx), cut.rx + cut.rw)
        readonly property real holeRight: Math.min(Math.max(cut.hx + cut.hw, cut.rx), cut.rx + cut.rw)

        // Arriba del hueco.
        Rectangle {
            x: cut.rx
            y: cut.ry
            width: cut.rw
            height: cut.bandTop - cut.ry
            color: "white"
        }

        // Abajo del hueco.
        Rectangle {
            x: cut.rx
            y: cut.bandBottom
            width: cut.rw
            height: cut.bottomEdge - cut.bandBottom
            color: "white"
        }

        // A los lados, a la altura del hueco.
        Rectangle {
            x: cut.rx
            y: cut.bandTop
            width: cut.holeLeft - cut.rx
            height: cut.bandBottom - cut.bandTop
            color: "white"
        }

        Rectangle {
            x: cut.holeRight
            y: cut.bandTop
            width: cut.rx + cut.rw - cut.holeRight
            height: cut.bandBottom - cut.bandTop
            color: "white"
        }
    }

    // El degradado del cuerpo de un cajón en la máscara del vidrio.
    component GlassBody: Rectangle {
        id: body

        readonly property real solid: Theme.glass.glassSolidUntil
        // Cuánto negro queda en la orilla (ver glassEdge).
        property real edge: Theme.glass.glassEdgeAlpha

        // De arriba hacia abajo (los cajones de las pestañas) o, con
        // `horizontal`, del borde izquierdo hacia la derecha (el del lado).
        property bool horizontal: false

        // En línea recta, como la referencia (ver Theme.glass).
        gradient: Gradient {
            orientation: body.horizontal ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0.0; color: "white" }
            GradientStop { position: body.solid; color: "white" }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, body.edge) }
        }
    }

    // ── Lo que se ve ──────────────────────────────────────────────────
    Item {
        id: stage

        anchors.fill: parent

        // Para Escape: el foco del teclado cae aquí cuando la ventana lo
        // recibe (solo con un cajón abierto).
        focus: true
        Keys.onEscapePressed: root.dismissed()

        // Lo de más abajo: con un cajón abierto, un clic en cualquier parte
        // que no sea un cajón ni una pestaña lo cierra. Al presionar y no al
        // soltar, como un menú.
        MouseArea {
            anchors.fill: parent
            enabled: root.modal
            acceptedButtons: Qt.AllButtons
            onPressed: root.dismissed()
        }

        // ── Lo que hay detrás, para el vidrio ──
        //
        // Una ventana de Wayland no ve lo que tiene debajo, así que el vidrio
        // trabaja sobre una captura de la pantalla (una sola foto, no video:
        // en vivo se capturaría a sí mismo). La foto se desenfoca un poco y
        // se vuelve textura; LiquidGlass la dobla en la orilla del cajón.
        ScreencopyView {
            id: backdropShot

            anchors.fill: parent
            visible: false
            // Solo con el vidrio de foto: con una fuente puesta, Quickshell
            // toma una captura de la pantalla entera al crearse y la guarda
            // (14 MB a 2304x1440) aunque nadie la use.
            captureSource: root.photoGlass ? root.screen : null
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

        FrameShape {
            anchors.fill: parent

            // Sin nada que dibujar (pantalla completa y escondida), ni se
            // intenta: el hueco sería la pantalla entera.
            visible: root.thickness > 0.01 || root.tabsProgress > 0.01 || root.leftProgress > 0.01
                     || root.rightProgress > 0.01 || root.sideProgress > 0.01

            fill: Theme.frame.fill

            // El negro de los cajones de las pestañas se va volviendo transparente: la
            // máscara deja el marco opaco y baja la opacidad solo dentro del
            // cajón. Con hyprglass, el vidrio en vivo queda debajo y se ve por
            // ahí. Sin él, encima va LiquidGlass, que lo tapa entero; esto es
            // lo que se ve si la captura de pantalla no llega.
            // Con Liquid Glass apagado no hay nada que aclarar: sin capa
            // aparte, una pasada menos a pantalla completa.
            layer.enabled: !Theme.solidPanels
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: glassMask
                // La máscara de MultiEffect es un UMBRAL, no una multiplicación:
                // con 0 y 0, todo lo que no es transparente del todo pasa
                // entero (por eso el primer intento se veía negro). Con 0.5 y
                // 1 la transición va de 0 a 1 y el degradado se respeta.
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            band: root.band
            side: root.thickness
            topRadius: root.ui.frame.screenRadius * Math.max(root.frameProgress, root.tabsProgress)
            bottomRadius: root.ui.frame.screenRadius * root.frameProgress

            leftX: root.leftEdge
            leftDepth: root.leftDepth
            leftWing: root.lerp(root.ui.frame.wing, root.ui.frame.drawerWing, root.leftProgress)
            leftCorner: root.lerp(root.ui.frame.corner, root.ui.frame.drawerCorner, root.leftProgress)

            rightX: root.rightEdge
            rightDepth: root.rightDepth
            rightWing: root.lerp(root.ui.frame.wing, root.ui.frame.drawerWing, root.rightProgress)
            rightCorner: root.lerp(root.ui.frame.corner, root.ui.frame.drawerCorner, root.rightProgress)

            drawerX: root.sideEdge
            drawerTop: root.sideTop
            drawerBottom: root.sideTop + root.sideHeight
            drawerWing: root.ui.frame.wing
            drawerCorner: root.ui.frame.menuCorner

            // Las notificaciones ya no engordan el borde: flotan (ver abajo).
        }

        // La máscara del vidrio (no se ve; solo le dice al marco dónde ser
        // opaco). Blanco = negro del marco; menos opaco = más vidrio.
        //
        // Son piezas que NO se enciman: un degradado encima de un blanco
        // quedaría blanco. Blanco todo menos el cuerpo de los dos cajones de
        // las pestañas, que van con degradado. Un cajón cerrado mide 0 de
        // alto, y su columna queda cubierta por la pieza de debajo de él.
        Item {
            id: glassMask

            anchors.fill: parent
            visible: false
            layer.enabled: true

            // La franja de arriba con las dos pestañas, de lado a lado.
            Rectangle {
                width: parent.width
                height: root.tabDepth
                color: "white"
            }

            // Los bordes de los lados, debajo de la franja.
            Rectangle {
                y: root.tabDepth
                width: root.thickness
                height: Math.max(0, parent.height - root.tabDepth)
                color: "white"
            }

            Rectangle {
                x: parent.width - root.thickness
                y: root.tabDepth
                width: root.thickness
                height: Math.max(0, parent.height - root.tabDepth)
                color: "white"
            }

            // Lo de en medio, entre los dos cajones, hasta abajo. El cajón
            // del lado (el menú de Arch) cae aquí y en la pieza de abajo: las
            // dos le dejan su hueco (SolidCut), donde va su degradado.
            SolidCut {
                rx: root.leftEdge
                ry: root.tabDepth
                rw: Math.max(0, root.rightEdge - root.leftEdge)
                rh: Math.max(0, parent.height - root.tabDepth)
            }

            // Debajo de cada cajón (el borde de abajo).
            SolidCut {
                rx: root.thickness
                ry: root.leftDepth
                rw: Math.max(0, root.leftEdge - root.thickness)
                rh: Math.max(0, parent.height - root.leftDepth)
            }

            Rectangle {
                x: root.rightEdge
                y: root.rightDepth
                width: Math.max(0, parent.width - root.thickness - root.rightEdge)
                height: Math.max(0, parent.height - root.rightDepth)
                color: "white"
            }

            // Los cuerpos: opacos pegados a la pestaña hasta `glassSolidUntil`
            // de su altura, y de ahí se vuelven vidrio hacia la orilla de abajo.
            GlassBody {
                edge: root.glassEdge
                x: root.thickness
                y: root.tabDepth
                width: Math.max(0, root.leftEdge - root.thickness)
                height: Math.max(0, root.leftDepth - root.tabDepth)
            }

            GlassBody {
                edge: root.glassEdge
                x: root.rightEdge
                y: root.tabDepth
                width: Math.max(0, parent.width - root.thickness - root.rightEdge)
                height: Math.max(0, root.rightDepth - root.tabDepth)
            }

            // El del lado: opaco pegado al borde izquierdo y vidrio hacia
            // su orilla derecha.
            GlassBody {
                edge: root.glassEdge
                horizontal: true
                // Sin `visible: sidePanelPresent`: dentro de la máscara (que
                // no se ve) cambiar `visible` no la vuelve a dibujar y el
                // cajón se quedaba sin negro. Cerrado mide 0 de ancho.
                x: root.thickness
                y: root.sideTop
                width: Math.max(0, root.sideEdge - root.thickness)
                height: root.sideHeight
            }
        }

        // ── El vidrio de los cajones de las pestañas ──
        //
        // Del tamaño del cajón tal como va en la animación, debajo de su
        // contenido. Solo aparece cuando ya hay foto de lo de atrás.
        LiquidGlass {
            id: leftGlass

            x: root.thickness
            y: root.tabDepth
            width: Math.max(0, root.leftEdge - root.thickness)
            height: Math.max(0, root.leftDepth - root.tabDepth)

            visible: root.photoGlass && root.leftPanelPresent && backdropShot.hasContent && height > 1

            fromLeft: true
            backdrop: backdropTexture
            screenOrigin: Qt.point(x, y)
            screenSize: Qt.size(root.width, root.height)
            cornerRadius: root.lerp(root.ui.frame.corner, root.ui.frame.drawerCorner, root.leftProgress)
        }

        LiquidGlass {
            id: rightGlass

            x: root.rightEdge
            y: root.tabDepth
            width: Math.max(0, root.width - root.thickness - root.rightEdge)
            height: Math.max(0, root.rightDepth - root.tabDepth)

            visible: root.photoGlass && root.rightPanelPresent && backdropShot.hasContent && height > 1

            backdrop: backdropTexture
            screenOrigin: Qt.point(x, y)
            screenSize: Qt.size(root.width, root.height)
            cornerRadius: root.lerp(root.ui.frame.corner, root.ui.frame.drawerCorner, root.rightProgress)
        }

        // El del lado (el menú de Arch): sale del borde izquierdo, libre
        // arriba, abajo y a la derecha.
        LiquidGlass {
            id: sideGlass

            x: root.thickness
            y: root.sideTop
            width: Math.max(0, root.sideEdge - root.thickness)
            height: root.sideHeight

            visible: root.photoGlass && root.sidePanelPresent && backdropShot.hasContent && width > 1

            fromSide: true
            backdrop: backdropTexture
            screenOrigin: Qt.point(x, y)
            screenSize: Qt.size(root.width, root.height)
            cornerRadius: root.ui.frame.menuCorner
        }

        // ── Las notificaciones ──
        //
        // Flotan: no hay negro del marco detrás, cada tarjeta trae su fondo.
        // El área va del borde derecho hacia adentro, debajo de la pestaña, y
        // recorta por la derecha: las tarjetas entran deslizándose desde
        // detrás del borde (con el mismo rebote que los cajones) y al cerrar
        // vuelven a él. A la izquierda deja aire para que el rebote no se
        // corte.
        Item {
            id: notificationArea

            readonly property int overshootRoom: root.ui.px(32)

            x: root.width - root.thickness - root.notificationsWidth - notificationArea.overshootRoom
            y: root.tabDepth
            width: root.notificationsWidth + notificationArea.overshootRoom
            height: Math.max(0, root.height - root.tabDepth - root.thickness - notificationArea.bottomRoom)
            clip: true

            // Hacerse a un lado con la misma curva que el portapapeles sube.
            property real bottomRoom: root.notificationsBottomInset

            Behavior on bottomRoom {
                NumberAnimation {
                    duration: Theme.frame.openDuration
                    easing.type: Easing.OutCubic
                }
            }

            visible: root.notificationsPresent

            // Solo lo que se ve se come los clics; debajo, pasan.
            MouseArea {
                x: notificationArea.overshootRoom
                width: root.notificationsWidth
                height: Math.min(parent.height, root.notificationsHeight)
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: notificationHolder

                x: notificationArea.overshootRoom + root.notifSlide
                width: root.notificationsWidth
                height: parent.height

                // Aquí no hay figura que crecer: se ven desde que empiezan a
                // entrar, y se apagan al final de la salida.
                opacity: Math.max(0, Math.min(1, root.notifProgress * 2.5))
            }
        }

        // ── El cajón de la pestaña izquierda ──
        //
        // Igual que el de la derecha (abajo): el área es el cajón tal como va
        // en la animación y recorta; el contenido está donde va a quedar.
        Item {
            id: leftPanelArea

            x: root.thickness
            y: root.tabDepth
            width: Math.max(0, root.leftEdge - root.thickness)
            height: Math.max(0, root.leftDepth - root.tabDepth)
            clip: true

            visible: root.leftPanelPresent

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: leftPanelHolder

                // Centrado en el cajón abierto (si fuera más angosto que su
                // pestaña), contado desde el borde del marco.
                x: Math.round((root.leftOpenWidth - root.leftWidth) / 2)
                y: -6 * (1 - opacity)
                width: root.leftWidth
                height: root.leftHeight
                opacity: root.contentOpacity(root.leftProgress)
            }
        }

        // ── El cajón de la pestaña derecha ──
        //
        // El área es el cajón TAL COMO VA en la animación (su orilla y su
        // fondo se mueven), y recorta. El contenido no se mueve: está donde
        // va a quedar, y el cajón lo va destapando al crecer. Sin el
        // recorte, el contenido aparecería entero por fuera de una figura
        // que todavía no termina de abrirse.
        Item {
            id: rightPanelArea

            x: root.rightEdge
            y: root.tabDepth
            width: Math.max(0, root.width - root.thickness - root.rightEdge)
            height: Math.max(0, root.rightDepth - root.tabDepth)
            clip: true

            visible: root.rightPanelPresent

            // Un clic en el fondo del cajón no debe llegar a la capa de
            // abajo, que lo cerraría. Va antes que el contenido: queda debajo
            // y los botones se llevan sus clics primero.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: rightPanelHolder

                // Centrado en el cajón abierto (el calendario es más angosto
                // que su pestaña), contado desde la orilla animada.
                x: Math.round(root.width - root.thickness - root.rightOpenWidth
                              + (root.rightOpenWidth - root.rightWidth) / 2 - rightPanelArea.x)
                y: -6 * (1 - opacity)
                width: root.rightWidth
                height: root.rightHeight
                opacity: root.contentOpacity(root.rightProgress)
            }
        }

        // ── El cajón del borde izquierdo ──
        Item {
            id: sidePanelArea

            x: root.thickness
            y: root.sideTop
            width: Math.max(0, root.sideEdge - root.thickness)
            height: root.sideHeight
            clip: true

            visible: root.sidePanelPresent

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: sidePanelHolder

                x: -10 * (1 - opacity)
                width: root.sidePanelWidth
                height: root.sideHeight
                opacity: root.contentOpacity(root.sideProgress)
            }
        }

        // ── Las pestañas ──
        //
        // El detector de hover vive aquí, como ANCESTRO de los botones de las
        // dos pestañas: el hover llega primero a los botones y luego sube
        // hasta aquí. Un detector hermano competiría con ellos por el ratón.
        //
        // Cubre todo el ancho de arriba, pero solo siente al ratón donde la
        // máscara lo deja pasar: la franja y las pestañas, no el hueco de en
        // medio ni los lados.
        Item {
            id: topZone

            width: root.width
            height: root.revealed ? root.tabDepthTarget
                                  : Math.max(root.sideTarget, root.ui.frame.revealStrip)

            HoverHandler {
                id: topHover

                onHoveredChanged: {
                    if (!root.autoHide)
                        return;

                    if (hovered) {
                        hideTimer.stop();
                        root.revealed = true;
                    } else if (!root.holding) {
                        hideTimer.restart();
                    }
                }
            }

            // Centrados en lo que baja la pestaña entera (marco incluido: todo
            // es el mismo negro), y al esconderse suben con ella.
            readonly property real itemsY: (root.thickness + root.barHeight) / 2
                                           - (1 - root.tabsProgress) * root.barHeight

            // El fondo de cada pestaña se queda con sus clics. Sin esto, con
            // un cajón abierto, el clic en un botón de la pestaña bajaría
            // también a la capa que cierra: el botón lo abriría y la capa lo
            // cerraría en el mismo clic. Van antes que los botones, así que
            // quedan debajo y los botones reciben primero.
            MouseArea {
                width: root.thickness + root.leftTabWidth
                height: root.tabDepth
                acceptedButtons: Qt.AllButtons
            }

            MouseArea {
                x: root.width - root.thickness - root.rightTabWidth
                width: root.thickness + root.rightTabWidth
                height: root.tabDepth
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: leftHolder

                x: root.thickness + root.pad
                y: Math.round(topZone.itemsY - height / 2)
                width: childrenRect.width
                height: childrenRect.height
                opacity: root.tabsProgress
            }

            Item {
                id: rightHolder

                x: root.width - root.thickness - root.pad - width
                y: Math.round(topZone.itemsY - height / 2)
                width: childrenRect.width
                height: childrenRect.height
                opacity: root.tabsProgress
            }
        }
    }
}
