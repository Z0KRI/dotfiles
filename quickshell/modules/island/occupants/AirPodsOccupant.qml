// Tus AirPods en la isla, como en el iPhone: al conectarlos un aviso de una
// línea con su nombre y la batería, y al cambiar el control de ruido (desde el
// Centro de control o apretando el tallo) el modo nuevo.
//
// Se va solo, como el volumen. Va por encima de él (70 contra 60) y por debajo
// de las notificaciones.
//
// Una línea, como el teclado o el iPhone (DevicePeek), con dos detalles
// propios de los AirPods:
//
//   · Al CONECTARSE, el dibujito de la izquierda GIRA —el mismo giro del
//     iPhone (assets/airpods/connect.gif, horneado sobre el negro de la isla)—.
//     Es un GIF y no un WebP a propósito: el WebP animado necesita el plugin
//     qt6-imageformats, que no siempre está, y entonces no se ve nada; el GIF
//     lo decodifica Qt siempre. Es el aviso de que acaban de entrar. En un
//     cambio de modo de ruido no gira:
//     ahí la silueta se queda quieta, que no es una conexión nueva.
//
//   · Su batería es un ARO y no la barra horizontal, con el porcentaje al
//     lado: así iOS distingue los AirPods del resto. El color es el de
//     siempre (verde cargando, ámbar con poca, rojo al límite); del modo de
//     ahorro no se sabe —un audífono no lo tiene—.
//
// Su ancho sigue al texto con la misma cuenta (PeekWidth).

import QtQuick
import Quickshell
import qs.domain.island
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.utils
import qs.domain.airpods

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "airpods"
    priority: 70

    // De acompañante, en la pastilla de la derecha: los audífonos.
    compactGlyph: Theme.systemIcons.device.headphones

    ephemeral: true
    timeout: 3200

    contentHeight: root.ui.island.closedHeight

    // Qué enseña a la derecha: "battery" al conectarse, "mode" al cambiar de
    // modo de ruido.
    property string reason: "battery"

    // El giro es la seña de "acaban de conectarse": solo en esa cara, no al
    // cambiar de modo de ruido.
    readonly property bool spinning: root.reason === "battery"

    function show(reason): void {
        root.reason = reason;
        root.poke();
    }

    // Al arrancar la shell no se avisa de que ya estaban conectados: Bluetooth
    // y LibrePods publican su estado de golpe y no es ninguna novedad.
    property bool armed: false

    Timer {
        interval: 2500
        running: true
        onTriggered: root.armed = true
    }

    // Recién conectados, LibrePods tarda unos segundos en leer el modo de
    // verdad (antes marca el primero de su lista). Ese cambio no es tuyo, y
    // el aviso de conexión ya está en pantalla: no se anuncia.
    Timer {
        id: settling
        interval: 6000
    }

    Connections {
        target: AirPods

        function onConnectedChanged() {
            if (!AirPods.connected)
                return;

            settling.restart();
            if (root.armed)
                root.show("battery");
        }

        // LibrePods tarda un poco en leer la batería: cuando llega, el aviso
        // de conexión se queda lo suyo para que se alcance a ver.
        function onPiecesChanged() {
            if (root.active && root.reason === "battery")
                root.poke();
        }

        // Lo mismo si LibrePods arranca con ellos ya conectados.
        function onControllableChanged() {
            settling.restart();
        }

        function onModeChanged() {
            if (root.armed && AirPods.connected && !settling.running && AirPods.mode !== "")
                root.show("mode");
        }
    }

    // ── lo que enseña ─────────────────────────────────────────────
    //
    // Derecha: el modo nuevo, o la batería (la del AirPod más bajo; el
    // estuche no cuenta). Sin batería todavía, solo "Conectados".
    readonly property bool showsMode: root.reason === "mode" && AirPods.mode !== ""
    readonly property bool hasBattery: AirPods.pieces.some(p => p.id !== "case")
    readonly property bool charging: AirPods.pieces.some(p => p.id !== "case" && p.charging)

    // El aro solo sale en la cara de la batería; en la del modo de ruido
    // manda el ícono del modo, que esa cara no es de batería.
    readonly property bool showsRing: !root.showsMode && root.hasBattery
    readonly property real ringLevel: root.showsRing ? AirPods.lowest : -1

    readonly property string detailIcon: root.showsMode
        ? Theme.systemIcons.airpods[AirPods.mode]
        : ""

    // Con el aro, el porcentaje al lado; en la cara del modo, su texto; y
    // mientras no haya batería leída, "Conectados".
    readonly property string detailText: {
        if (root.showsMode)
            return AirPods.modes.find(m => m.id === AirPods.mode)?.short ?? "";
        if (!root.hasBattery)
            return "Conectados";
        return Math.round(AirPods.lowest * 100) + "%";
    }

    // El cuadro del dibujito. Un poco mayor que un glifo normal para que el
    // giro se alcance a ver; el webp es más ancho que alto y entra centrado.
    readonly property int glyphSize: Math.round(root.ui.island.peekGlyph * 1.7)

    PeekWidth {
        id: measure
        ui: root.ui
        title: AirPods.name
        detailText: root.detailText
        hasDetailIcon: root.detailIcon !== ""
        detailRing: root.showsRing
        glyphSize: root.glyphSize
    }

    contentWidth: measure.width

    view: Component {
        DevicePeek {
            anchors.fill: parent

            // A la izquierda, los AirPods de verdad. Al conectarse, el giro
            // del iPhone; si no (un cambio de modo), la silueta quieta. Las
            // dos se tiñen igual que el resto del aviso.
            glyphSize: root.glyphSize
            glyphItem: Component {
                Item {
                    AirPodsGlyph {
                        anchors.fill: parent
                        color: Theme.island.fg
                        visible: !root.spinning
                    }

                    AnimatedImage {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectFit
                        source: Quickshell.shellPath("assets/airpods/connect.gif")
                        visible: root.spinning
                        playing: root.spinning
                        // Mientras el aviso está puesto da vueltas; se repite
                        // solo. Pausado cuando no se ve, para no gastar.
                        paused: !root.spinning
                    }
                }
            }

            title: AirPods.name
            detailIcon: root.detailIcon
            detailText: root.detailText

            // La batería en aro, con el color del estado y el porcentaje al
            // lado. Del modo de ahorro no se sabe (un audífono no lo tiene),
            // así que el color solo distingue cargando, poca y al límite.
            ringLevel: root.ringLevel
            ringCharging: root.charging

            dim: !root.showsMode && !root.hasBattery
        }
    }
}
