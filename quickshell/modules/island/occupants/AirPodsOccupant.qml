// Tus AirPods, como en el iPhone.
//
// Al CONECTARLOS, la isla se despliega a una tarjeta con los audífonos
// girando —el mismo render que enseña iOS— junto a su batería en aro, y a los
// pocos segundos se pliega sola. Es el único ocupante con un asset de verdad:
// un clip WebP, horneado sobre negro (el fondo de la isla) para que encaje sin
// costura y sin los dientes de sierra que deja la transparencia en un GIF.
//
// Lo demás es peek pequeño, como el volumen: al cambiar el control de ruido
// enseña el modo nuevo, y cuando LibrePods lee la batería la refresca. Ahí la
// batería es un ARO y no la barra horizontal, que es como iOS distingue los
// AirPods del resto.
//
// Va por encima del volumen (70 contra 60) y por debajo de las notificaciones.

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

    // El de la conexión dura más: hay una animación que se tiene que ver.
    timeout: root.reason === "connect" ? 4600 : 3200

    contentHeight: root.ui.island.closedHeight

    // ── desplegado: la tarjeta de conexión ────────────────────────
    expandable: true

    // Pero NO al pasar el ratón: la tarjeta sale sola al conectar y no se
    // vuelve a invocar. Si se abriera por hover, rozar la píldora del modo de
    // ruido sacaría el GIF de la conexión, que no viene a cuento.
    expandOnHover: false

    expandedWidth: root.ui.island.openWidth
    expandedHeight: root.ui.island.openHeight

    readonly property url connectClip: Quickshell.shellPath("assets/airpods/connect.webp")

    // "connect" al conectar (tarjeta), "mode" al cambiar de ruido, "battery"
    // al refrescar el nivel (los dos últimos, peek pequeño).
    property string reason: "battery"

    function show(reason): void {
        root.reason = reason;
        root.poke();
    }

    // Al conectar: se despliega la tarjeta y se programa su cierre. El peek
    // queda debajo —el aro— para los últimos instantes, como un aterrizaje.
    function connected(): void {
        root.reason = "connect";
        root.expanded = true;
        root.poke();
        connectHold.restart();
    }

    Timer {
        id: connectHold
        interval: 4000
        onTriggered: {
            if (root.reason === "connect")
                root.collapse();
        }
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
    // la tarjeta de conexión ya está en pantalla: no se anuncia.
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
                root.connected();
        }

        // LibrePods tarda un poco en leer la batería: cuando llega, el aviso
        // se queda lo suyo para que se alcance a ver. Vale para el peek y para
        // la tarjeta (su aro lee el nivel en vivo y se actualiza solo).
        function onPiecesChanged() {
            if (root.active && (root.reason === "battery" || root.reason === "connect"))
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

    // Con el aro no hay texto a la derecha; sí en la cara del modo, y mientras
    // no haya batería leída ("Conectados").
    readonly property string detailText: {
        if (root.showsMode)
            return AirPods.modes.find(m => m.id === AirPods.mode)?.short ?? "";
        if (!root.hasBattery)
            return "Conectados";
        return "";
    }

    // Un punto más grande que un glifo normal: la silueta tiene más detalle.
    readonly property int glyphSize: Math.round(root.ui.island.peekGlyph * 1.3)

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

    // ── plegado: el peek pequeño ──────────────────────────────────
    view: Component {
        DevicePeek {
            anchors.fill: parent

            // La silueta de AirPods de verdad, no el glifo de audífonos
            // genérico. Se tiñe del mismo color que el resto del aviso.
            glyphSize: root.glyphSize
            glyphItem: Component {
                AirPodsGlyph {
                    color: Theme.island.fg
                }
            }

            title: AirPods.name
            detailIcon: root.detailIcon
            detailText: root.detailText

            // La batería en aro, con el color del estado. Del modo de ahorro
            // no se sabe (un audífono no lo tiene), así que el color solo
            // distingue cargando, poca y al límite.
            ringLevel: root.ringLevel
            ringCharging: root.charging

            dim: !root.showsMode && !root.hasBattery
        }
    }

    // ── desplegado: la tarjeta de conexión, como el banner de iOS ──
    expandedView: Component {
        Item {
            anchors.fill: parent
            anchors.topMargin: root.ui.island.openTopRadius
            anchors.leftMargin: root.ui.island.openStart
            anchors.rightMargin: root.ui.island.openEnd
            anchors.bottomMargin: root.ui.island.openBottom

            // Los audífonos girando. El clip ya viene sobre negro, el mismo
            // fondo de la isla, así que no hay recorte que se note: encaja. Se
            // crea de cero cada vez que se despliega, así que arranca el giro
            // desde el principio sin pedírselo.
            AnimatedImage {
                id: spin

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                height: parent.height
                width: spin.implicitHeight > 0
                    ? Math.round(height * spin.implicitWidth / spin.implicitHeight)
                    : height

                source: root.connectClip
                playing: true
                smooth: true
                fillMode: Image.PreserveAspectFit
                cache: true
            }

            // Todo lo de la derecha, centrado en el hueco que deja el GIF:
            // el nombre arriba y, debajo, el aro con el porcentaje. Centrado y
            // no pegado al GIF para que la tarjeta no quede coja a la derecha.
            Column {
                // Centrado en el hueco a la derecha del GIF (eje X por `x`,
                // eje Y por el ancla: son independientes).
                x: spin.width + (parent.width - spin.width - width) / 2
                anchors.verticalCenter: parent.verticalCenter

                spacing: root.ui.px(12)

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: AirPods.name
                    color: Theme.island.fg
                    font.pixelSize: root.ui.island.openTitle
                    font.weight: Font.DemiBold
                }

                // El aro grande con el porcentaje al lado, como abajo del
                // banner de iOS. Sin batería leída todavía, solo "Conectados".
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.ui.px(12)

                    RingMeter {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.hasBattery

                        level: AirPods.lowest
                        tint: Theme.batteryTint(AirPods.lowest, root.charging, false)
                        fontSize: root.ui.island.openTitle
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.ui.px(1)

                        Label {
                            visible: root.hasBattery
                            text: Math.round(AirPods.lowest * 100) + "%"
                            color: Theme.batteryTint(AirPods.lowest, root.charging, false)
                            font.pixelSize: root.ui.island.openTitle
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                        }

                        Label {
                            text: root.charging && root.hasBattery ? "Cargando" : "Conectados"
                            color: Theme.island.muted
                            font.pixelSize: root.ui.island.openSubtitle
                        }
                    }
                }
            }
        }
    }
}
