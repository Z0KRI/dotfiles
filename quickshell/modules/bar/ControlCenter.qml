// Centro de control, estilo macOS Tahoe.
// Cuadrícula de dos columnas; el texto de Wi-Fi y Bluetooth y el botón
// redondo de Sonido abren su detalle. Los detalles terminan en un botón a su
// sección de Ajustes, y el panel en "Ajustes del sistema…", como en macOS.
//
// Crece desde la pestaña derecha del marco (BarFrame lo pone en el cajón
// `rightPanel`): no tiene fondo propio, su fondo es el negro del marco.

import QtQuick
import Quickshell
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.core.components.templates
import qs.domain.network
import qs.domain.airpods
import qs.domain.bluetooth
import qs.domain.audio
import qs.domain.media
import qs.domain.desktop
import qs.domain.session
import qs.domain.notifications
import qs.domain.phone
import qs.domain.settings
import qs.domain.taildrop

FrameDrawer {
    id: root

    padding: root.ui.px(16)
    // Arriba ya está el aire de la pestaña: el contenido empieza justo debajo.
    topPadding: root.ui.px(8)
    panelWidth: root.ui.px(372)

    // ── Medidas de la cuadrícula ────────────────────────────
    // Con las proporciones del de macOS Tahoe: una celda mide de alto casi la
    // mitad de su ancho (72 contra 164), y los botones redondos de acceso
    // rápido miden lo mismo que una fila. Las píldoras, tarjetas y botones
    // sacan sus círculos e íconos de este alto, así que para afinar todo el
    // panel basta con mover estos números.
    readonly property int cellGap: root.ui.px(12)
    readonly property int cellHeight: root.ui.px(72)
    readonly property int fullWidth: root.panelWidth - root.padding * 2
    readonly property int halfWidth: (root.fullWidth - root.cellGap) / 2
    readonly property int tallHeight: root.cellHeight * 2 + root.cellGap

    // Página visible: "home", "wifi", "bluetooth", "taildrop", "sound" o
    // "airpods".
    property string page: "home"

    // En qué página se abre. Casi siempre el inicio; el ícono de Wi-Fi de la
    // barra lo abre directo en la lista de redes.
    property string startPage: "home"

    // A los AirPods se llega desde Bluetooth, desde Sonido o desde su ícono
    // en la barra: "‹" regresa a la que te trajo (desde la barra, al inicio).
    property string airpodsFrom: "bluetooth"

    function openAirPods(from): void {
        root.airpodsFrom = from;
        root.page = "airpods";
    }

    // Si se desconectan (o se cierra LibrePods) con su página abierta, no se
    // queda una página vacía.
    readonly property bool airpodsGone: root.page === "airpods"
                                        && !(AirPods.connected && AirPods.controllable)
    onAirpodsGoneChanged: {
        if (root.airpodsGone)
            root.page = root.airpodsFrom;
    }

    // Buscar redes solo mientras ves la lista de Wi-Fi. Con start/stop y no
    // con un sí/no: Ajustes también puede estar buscando, y cerrar este panel
    // no debe apagarle la búsqueda.
    readonly property bool wantsScan: root.open && root.page === "wifi"
    onWantsScanChanged: {
        if (root.wantsScan)
            WifiControl.startScan();
        else
            WifiControl.stopScan();
    }

    // La lista de redes, como la quiere un Repeater que no se reconstruya.
    //
    // Las redes van por nombre (ver WifiControl.byName): así la lista no se
    // rehace entera en cada búsqueda.
    readonly property var wifiNames: WifiControl.powered ? WifiControl.networkNames : []

    // El panel se crea al abrirse y se destruye al terminar de cerrarse
    // (BarFrame). Lo que enciende al abrirse lo apaga al cerrarse, y por si
    // lo destruyen abierto (desconectar el monitor, o pasar directo al
    // calendario), también al morir.
    property bool watching: false

    onOpened: {
        if (root.startPage === "airpods")
            root.airpodsFrom = "home";
        root.page = root.startPage;
        if (!root.watching) {
            PhoneService.watch();
            Taildrop.watch();
            root.watching = true;
        }
    }

    onClosed: {
        if (root.watching) {
            PhoneService.unwatch();
            Taildrop.unwatch();
            root.watching = false;
        }
    }

    Component.onDestruction: {
        if (root.watching) {
            PhoneService.unwatch();
            Taildrop.unwatch();
        }
        if (root.wantsScan)
            WifiControl.stopScan();
    }

    // Cierra el panel y abre Ajustes en esa sección.
    function openSettings(section): void {
        root.run(() => SettingsControl.open(section));
    }

    component SectionLabel: Label {
        // Sus propias medidas: un componente en línea no ve las del archivo.
        readonly property Metrics ui: Theme.metrics(Screen.width)

        color: Theme.glass.contentMuted
        font.pixelSize: ui.font.small
        font.weight: Font.DemiBold
        topPadding: ui.px(4)
        bottomPadding: ui.px(4)
    }

    component TileTitle: Label {
        // Sus propias medidas: un componente en línea no ve las del archivo.
        readonly property Metrics ui: Theme.metrics(Screen.width)

        color: Theme.glass.content
        font.pixelSize: ui.font.small + 2
        font.weight: Font.DemiBold
    }

    // ── Inicio ──────────────────────────────────────────────
    PanelPage {
        visible: root.page === "home"
        bodySpacing: root.cellGap

        // Filas 1–2: Wi-Fi y Bluetooth · Reproduciendo
        Row {
            spacing: root.cellGap

            Column {
                spacing: root.cellGap

                ControlPill {
                    width: root.halfWidth
                    height: root.cellHeight
                    enabled: WifiControl.available
                    icon: Theme.systemIcons.wifi[WifiControl.level]
                    title: "Wi-Fi"
                    subtitle: WifiControl.status
                    active: WifiControl.powered
                    onToggled: WifiControl.toggle()
                    onOpened: root.page = "wifi"
                }

                ControlPill {
                    width: root.halfWidth
                    height: root.cellHeight
                    enabled: BluetoothControl.available
                    icon: Theme.systemIcons.bluetooth[BluetoothControl.powered ? "on" : "off"]
                    title: "Bluetooth"
                    subtitle: BluetoothControl.status
                    active: BluetoothControl.powered
                    onToggled: BluetoothControl.toggle()
                    onOpened: root.page = "bluetooth"
                }
            }

            NowPlayingTile {
                width: root.halfWidth
                height: root.tallHeight
                title: Player.hasTrack ? Player.title : "No se reproduce nada"
                subtitle: Player.hasTrack ? Player.artist : ""
                artUrl: Player.hasTrack ? Player.artUrl : ""
                artGlyph: Theme.systemIcons.cover[Player.kind]
                playing: Player.isPlaying
                canControl: Player.canControl
                canGoPrevious: Player.canGoPrevious
                canGoNext: Player.canGoNext
                onPrevious: Player.previous()
                onToggle: Player.togglePlaying()
                onNext: Player.next()
            }
        }

        // Fila 3: iPhone · Micrófono
        Row {
            spacing: root.cellGap

            ControlPill {
                width: root.halfWidth
                height: root.cellHeight
                icon: Theme.systemIcons.device.phone
                title: "iPhone"
                subtitle: PhoneService.status
                active: PhoneService.active
                onToggled: PhoneService.toggle()
                onOpened: root.openSettings("iphone")
            }

            ControlTile {
                width: root.halfWidth
                height: root.cellHeight
                enabled: Microphone.available
                opacity: enabled ? 1 : 0.45

                TileTitle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    text: "Micrófono"
                }

                LineSlider {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: root.ui.px(22)
                    value: Microphone.shownVolume
                    leadingIcon: Microphone.silent ? Theme.systemIcons.micOff : Theme.systemIcons.mic
                    onMoved: value => Microphone.setVolume(value)
                }
            }
        }

        // Filas 4–5: accesos rápidos · No molestar
        Row {
            spacing: root.cellGap

            Item {
                width: root.halfWidth
                height: root.tallHeight

                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: root.cellGap

                    ControlButton {
                        width: root.cellHeight
                        height: root.cellHeight
                        icon: Theme.systemIcons.darkMode
                        active: Appearance.dark
                        onClicked: Appearance.toggle()
                    }

                    // Tu AirDrop. Encendido (blanco) = estás recibiendo. El
                    // clic abre su página, como el botón de AirDrop en macOS:
                    // ahí está el interruptor de recibir y tus dispositivos.
                    // Mandar no pasa por aquí: es arrastrar a la isla o el clic
                    // derecho de Nautilus.
                    ControlButton {
                        width: root.cellHeight
                        height: root.cellHeight
                        enabled: Taildrop.installed
                        opacity: enabled ? 1 : 0.45
                        icon: Theme.systemIcons.taildrop.icon
                        active: Taildrop.receiving
                        onClicked: root.page = "taildrop"
                    }

                    ControlButton {
                        width: root.cellHeight
                        height: root.cellHeight
                        icon: Theme.systemIcons.screenshot
                        onClicked: root.run(() => QuickActions.screenshot())
                    }

                    ControlButton {
                        width: root.cellHeight
                        height: root.cellHeight
                        icon: Theme.systemIcons.colorPicker
                        onClicked: root.run(() => QuickActions.pickColor())
                    }
                }
            }

            ControlCard {
                width: root.halfWidth
                height: root.tallHeight
                icon: Theme.systemIcons.moon
                title: "No molestar"
                subtitle: DoNotDisturb.status
                active: DoNotDisturb.active
                onToggled: DoNotDisturb.toggle()
            }
        }

        // Pantalla
        ControlTile {
            width: root.fullWidth
            height: root.ui.px(78)

            TileTitle {
                anchors.top: parent.top
                anchors.left: parent.left
                text: "Pantalla"
            }

            LineSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: root.ui.px(26)
                value: Brightness.value
                leadingIcon: Theme.systemIcons.sunDim
                trailingIcon: Theme.systemIcons.sun
                onMoved: value => Brightness.setValue(value)
            }
        }

        // Sonido
        ControlTile {
            width: root.fullWidth
            height: root.ui.px(82)

            TileTitle {
                anchors.top: parent.top
                anchors.left: parent.left
                text: "Sonido"
            }

            LineSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: root.ui.px(30)
                value: Audio.muted ? 0 : Audio.volume
                leadingIcon: Theme.systemIcons.volume.low
                trailingIcon: Theme.systemIcons.volume.high
                actionIcon: Theme.systemIcons.audioOutput
                onMoved: value => Audio.setVolume(value)
                onActionClicked: root.page = "sound"
            }
        }

        // Ajustes del sistema, al pie como el "Editar controles" de macOS.
        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            icon: Theme.systemIcons.settings
            text: "Ajustes del sistema…"
            onClicked: root.openSettings("")
        }
    }

    // ── Wi-Fi ───────────────────────────────────────────────
    PanelPage {
        visible: root.page === "wifi"
        title: "Wi-Fi"
        showSwitch: WifiControl.available
        switchOn: WifiControl.powered
        onBack: root.page = "home"
        onSwitchToggled: WifiControl.toggle()

        SectionLabel {
            visible: WifiControl.powered
            text: "Redes"
        }

        // Con tope de alto: en un edificio salen 30 redes y el cajón llegaba
        // al piso. El modelo son los nombres (ver `wifiNames` arriba).
        ScrollList {
            Repeater {
                model: ScriptModel {
                    values: root.wifiNames
                }

                ChoiceRow {
                    id: networkRow

                    // Aquí `modelData` es solo el NOMBRE de la red (el modelo
                    // son los nombres); el resto se busca en WifiControl.byName.
                    required property var modelData
                    readonly property var network: WifiControl.byName[networkRow.modelData] ?? null

                    contentColor: Theme.glass.content
                    icon: networkRow.network ? Theme.systemIcons.wifi[networkRow.network.level] : ""
                    text: networkRow.modelData
                    subtitle: networkRow.network ? networkRow.network.detail : ""
                    trailingIcon: !networkRow.network || networkRow.network.open ? "" : Theme.systemIcons.lock
                    selected: networkRow.network ? networkRow.network.connected : false

                    // Si la red pide contraseña, la hoja para escribirla está
                    // en Ajustes › Wi-Fi: se abre ahí.
                    onTriggered: {
                        WifiControl.choose(networkRow.modelData);
                        if (WifiControl.passwordNeededFor !== "")
                            root.openSettings("wifi");
                    }
                }
            }
        }

        SectionLabel {
            visible: WifiControl.powered && WifiControl.networks.length === 0
            text: "Buscando redes…"
        }

        Item { width: 1; height: root.ui.px(6) }

        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Ajustes de Wi-Fi…"
            onClicked: root.openSettings("wifi")
        }
    }

    // ── Taildrop ────────────────────────────────────────────
    //
    // Como el detalle de AirDrop: el interruptor de recibir y quién está a tu
    // alcance. Desde aquí no se manda (no hay archivos que mandar): eso es
    // arrastrar a la isla o el clic derecho de Nautilus, y lo dice abajo.
    PanelPage {
        visible: root.page === "taildrop"
        title: "Taildrop"
        showSwitch: Taildrop.installed
        switchOn: Taildrop.receiving
        onBack: root.page = "home"
        onSwitchToggled: Taildrop.toggleReceiving()

        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: Taildrop.problem !== "" ? Taildrop.problem
                : Taildrop.receiving ? "Recibes en " + Taildrop.downloadName
                : "No recibes archivos"
        }

        SectionLabel {
            visible: Taildrop.devices.length > 0
            text: "Tus dispositivos"
        }

        ScrollList {
            Repeater {
                // Las IP como modelo, por lo mismo que las redes de Wi-Fi.
                model: ScriptModel {
                    values: Taildrop.devices.map(device => device.ip)
                }

                ChoiceRow {
                    id: deviceRow

                    required property var modelData
                    readonly property var device: Taildrop.devices.find(device => device.ip === deviceRow.modelData) ?? null

                    contentColor: Theme.glass.content
                    icon: deviceRow.device
                        ? (Theme.systemIcons.taildrop.device[deviceRow.device.kind] ?? Theme.systemIcons.taildrop.device.desktop)
                        : ""
                    text: deviceRow.device ? deviceRow.device.name : ""
                    subtitle: deviceRow.device
                        ? [deviceRow.device.system, deviceRow.device.state].filter(part => part !== "").join(" · ")
                        : ""
                    selected: deviceRow.device ? deviceRow.device.online : false
                }
            }
        }

        SectionLabel {
            visible: Taildrop.installed && Taildrop.connected && Taildrop.devicesLoaded
                     && Taildrop.devices.length === 0
            text: "No hay otros dispositivos tuyos en Tailscale"
        }

        SectionLabel {
            visible: Taildrop.installed
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Para enviar, arrastra archivos o carpetas a la isla o usa clic derecho › "
                  + "Enviar con Tailscale en Nautilus."
        }

        Item { width: 1; height: root.ui.px(6) }

        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Ajustes de Taildrop…"
            onClicked: root.openSettings("taildrop")
        }
    }

    // ── Bluetooth ───────────────────────────────────────────
    PanelPage {
        visible: root.page === "bluetooth"
        title: "Bluetooth"
        showSwitch: BluetoothControl.available
        switchOn: BluetoothControl.powered
        onBack: root.page = "home"
        onSwitchToggled: BluetoothControl.toggle()

        SectionLabel {
            visible: BluetoothControl.powered
            text: "Dispositivos"
        }

        ScrollList {
            Repeater {
                // Por dirección, como el Wi-Fi (ver BluetoothControl.byAddress).
                model: ScriptModel {
                    values: BluetoothControl.powered ? BluetoothControl.deviceAddresses : []
                }

                ChoiceRow {
                    id: deviceRow

                    required property var modelData
                    readonly property var entry: BluetoothControl.device(deviceRow.modelData)

                    // Tus AirPods conectados (con LibrePods) abren su página, como
                    // en macOS; para desconectarlos hay un botón ahí dentro.
                    readonly property bool airpods: AirPods.owns(deviceRow.entry) && AirPods.controllable

                    contentColor: Theme.glass.content
                    icon: AirPods.looksLikeAirPods(deviceRow.entry)
                        ? Theme.systemIcons.airpodsPro
                        : Theme.systemIcons.device[deviceRow.entry.kind] ?? ""
                    text: deviceRow.entry.name
                    subtitle: deviceRow.airpods && AirPods.modeLabel !== ""
                        ? deviceRow.entry.detail + " · " + AirPods.modeLabel
                        : deviceRow.entry.detail
                    trailingIcon: deviceRow.airpods ? Theme.systemIcons.chevronRight : ""
                    selected: deviceRow.entry.connected
                    onTriggered: {
                        if (deviceRow.airpods)
                            root.openAirPods("bluetooth");
                        else
                            BluetoothControl.toggleDevice(deviceRow.modelData);
                    }
                }
            }
        }

        SectionLabel {
            visible: BluetoothControl.powered && BluetoothControl.devices.length === 0
            text: "No hay dispositivos emparejados."
        }

        Item { width: 1; height: root.ui.px(6) }

        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Ajustes de Bluetooth…"
            onClicked: root.openSettings("bluetooth")
        }
    }

    // ── Sonido ──────────────────────────────────────────────
    PanelPage {
        visible: root.page === "sound"
        title: "Sonido"
        onBack: root.page = "home"

        SectionLabel {
            text: "Salida"
        }

        ScrollList {
            Repeater {
                model: Audio.outputs

                ChoiceRow {
                    required property var modelData

                    contentColor: Theme.glass.content
                    icon: Theme.systemIcons.device[modelData.kind]
                    text: modelData.label
                    selected: modelData.selected
                    onTriggered: Audio.selectOutput(modelData.id)
                }
            }
        }

        // Con tus AirPods puestos, su control de ruido también está aquí,
        // como en el menú de sonido de macOS.
        SectionLabel {
            visible: AirPods.connected && AirPods.controllable
            text: "AirPods"
        }

        ChoiceRow {
            visible: AirPods.connected && AirPods.controllable
            contentColor: Theme.glass.content
            icon: Theme.systemIcons.airpodsPro
            text: AirPods.name
            subtitle: AirPods.modeLabel
            trailingIcon: Theme.systemIcons.chevronRight
            selected: true
            onTriggered: root.openAirPods("sound")
        }

        Item { width: 1; height: root.ui.px(6) }

        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Ajustes de sonido…"
            onClicked: root.openSettings("sound")
        }
    }

    // ── AirPods ─────────────────────────────────────────────
    // Lo del menú de macOS al tocar tus AirPods: batería de cada pieza,
    // control de ruido y detección de conversación. Todo sale de LibrePods
    // (ver domain/airpods/AirPods.qml).
    PanelPage {
        visible: root.page === "airpods"
        title: AirPods.name
        onBack: root.page = root.airpodsFrom

        // Batería: izquierdo · derecho · estuche (o una sola si son Max).
        Row {
            visible: AirPods.pieces.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.ui.spacing.md
            topPadding: root.ui.px(2)
            bottomPadding: root.ui.px(4)

            Repeater {
                model: AirPods.pieces

                BatteryGauge {
                    required property var modelData

                    label: modelData.label
                    level: modelData.level
                    charging: modelData.charging
                }
            }
        }

        SectionLabel {
            visible: AirPods.modes.length > 0
            text: "Control de ruido"
        }

        Repeater {
            model: AirPods.modes

            ChoiceRow {
                required property var modelData

                contentColor: Theme.glass.content
                opacity: modelData.enabled ? 1 : 0.4
                icon: Theme.systemIcons.airpods[modelData.id]
                text: modelData.label
                selected: modelData.active
                onTriggered: {
                    if (modelData.enabled)
                        AirPods.setMode(modelData.id);
                }
            }
        }

        SectionLabel {
            visible: AirPods.hasConversation
            text: "Conversación"
        }

        ChoiceRow {
            visible: AirPods.hasConversation
            contentColor: Theme.glass.content
            icon: Theme.systemIcons.airpods.conversation
            text: "Detección de conversación"
            subtitle: AirPods.conversation ? "Activada" : "Desactivada"
            selected: AirPods.conversation
            onTriggered: AirPods.toggleConversation()
        }

        // Conectados pero LibrePods aún no los ve (recién conectados, o
        // todavía hablando con ellos).
        SectionLabel {
            visible: AirPods.controllable && AirPods.modes.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Esperando a que LibrePods lea tus AirPods…"
        }

        Item { width: 1; height: root.ui.px(6) }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.ui.spacing.sm

            PillButton {
                text: "Desconectar"
                onClicked: {
                    BluetoothControl.toggleDevice(AirPods.address);
                    root.page = root.airpodsFrom;
                }
            }

            PillButton {
                text: "Ajustes de AirPods…"
                onClicked: root.openSettings("airpods")
            }
        }
    }
}