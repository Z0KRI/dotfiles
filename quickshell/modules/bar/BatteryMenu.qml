pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Menú de la batería: lo que sale al tocar la batería de la barra, como en
// macOS:
//
//   Batería                                   76 %
//   Fuente de energía: Batería
//   ( ) Cargar al 100 % esta vez     (enchufada y con carga optimizada)
//   ──────────
//   Modo de energía
//   (◉) Bajo consumo   ( ) Automático   ( ) Alto rendimiento
//   ──────────
//   Ninguna app está usando mucha energía
//   ──────────
//   Ajustes de batería…
//
// Crece desde la pestaña derecha, como el calendario (BarFrame lo pone en el
// cajón `rightPanel`). Existe solo mientras se ve: al nacer pide los modos de
// energía y empieza a medir las apps; al cerrarse deja de medir.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.templates
import qs.domain.power
import qs.domain.settings

FrameDrawer {
    id: root

    panelWidth: root.ui.px(270)
    padding: root.ui.px(12)
    topPadding: root.ui.px(6)

    Component.onCompleted: {
        BatteryHealth.refresh();
        EnergyUsage.startWatching();
    }
    Component.onDestruction: EnergyUsage.stopWatching()

    // Los títulos de sección, grises y chicos, como en los menús de macOS.
    component Caption: Label {
        width: parent ? parent.width : implicitWidth
        color: Theme.glass.contentMuted
        font.pixelSize: root.ui.window.fontCaption + 1
        wrapMode: Text.WordWrap
    }

    // Una opción que está puesta o no: círculo con su ícono (azul si lo
    // está) y el nombre. Toda la fila se toca. Así se ven los modos de
    // energía y "Cargar al 100 % esta vez": de un vistazo se sabe cuál está
    // activo, cosa que una fila de solo texto no dice.
    component ModeRow: Item {
        id: mode

        property string icon: ""
        property string label: ""
        property bool selected: false

        signal tapped()

        width: parent ? parent.width : implicitWidth
        height: root.ui.px(38)
        opacity: mode.enabled ? 1 : 0.45

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: -root.ui.px(6)
            anchors.rightMargin: -root.ui.px(6)
            radius: root.ui.px(8)
            color: hover.hovered ? Theme.glass.hover : "transparent"
        }

        Rectangle {
            id: bubble

            anchors.verticalCenter: parent.verticalCenter
            width: root.ui.px(28)
            height: width
            radius: width / 2
            color: mode.selected ? Theme.colors.accent : Qt.rgba(1, 1, 1, 0.14)

            Behavior on color {
                ColorAnimation { duration: 140 }
            }

            Icon {
                anchors.centerIn: parent
                icon: mode.icon
                size: root.ui.text(14)
                color: Theme.glass.content
                font.family: Theme.font.icon
            }
        }

        Label {
            anchors.left: bubble.right
            anchors.leftMargin: root.ui.px(10)
            anchors.verticalCenter: parent.verticalCenter
            text: mode.label
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontBody
        }

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            enabled: mode.enabled
            onTapped: mode.tapped()
        }
    }

    // ── Batería ─────────────────────────────────────────────
    Item {
        width: parent.width
        height: title.implicitHeight

        Label {
            id: title

            text: "Batería"
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontBody + 1
            font.weight: Font.Bold
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: Battery.percent >= 0
            text: Battery.percent + " %"
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.window.fontBody
        }
    }

    Caption {
        topPadding: root.ui.px(2)
        text: "Fuente de energía: " + BatteryHealth.powerSource
    }

    // "Quedan 3 h 20 min" o "Carga completa en 40 min", cuando UPower ya lo
    // sabe estimar. Lleno y enchufado no hay nada que contar.
    Caption {
        visible: Battery.remaining !== "" && !Battery.full && !(Battery.plugged && BatteryHealth.limited)
        text: Battery.plugged ? "Carga completa en " + Battery.remaining : "Quedan " + Battery.remaining
        bottomPadding: root.ui.px(2)
    }

    // Con carga optimizada, lo que UPower estima (hasta el 100 %) no vale.
    Caption {
        visible: Battery.plugged && (BatteryHealth.limited || BatteryHealth.fullOnce)
        text: BatteryHealth.fullOnce ? "Esta vez carga hasta 100 %"
            : (BatteryHealth.held ? "Carga en espera: funciona con el cargador" : "La carga se detendrá en 80 %")
        bottomPadding: root.ui.px(2)
    }

    // Apagado (gris) o encendido (azul), igual que en Ajustes.
    ModeRow {
        visible: Battery.plugged && BatteryHealth.fullOnceSupported && BatteryHealth.optimized
        enabled: !BatteryHealth.applying
        icon: Theme.systemIcons.batteryLevel.full
        label: "Cargar al 100 % esta vez"
        selected: BatteryHealth.fullOnce
        onTapped: BatteryHealth.setFullOnce(!BatteryHealth.fullOnce)
    }

    Separator {}

    // ── Modo de energía ─────────────────────────────────────
    Caption {
        text: "Modo de energía"
        font.weight: Font.DemiBold
    }

    Repeater {
        model: BatteryHealth.energyModes

        ModeRow {
            id: modeRow

            required property var modelData

            icon: modeRow.modelData.icon
            label: modeRow.modelData.label
            selected: BatteryHealth.energyMode === modeRow.modelData.value
            onTapped: BatteryHealth.setEnergyMode(modeRow.modelData.value)
        }
    }

    Caption {
        visible: BatteryHealth.energyModes.length === 0
        text: BatteryHealth.infoLoaded
            ? "Necesita power-profiles-daemon: corre ./install.sh en tus dotfiles."
            : "Leyendo los modos de energía…"
    }

    Separator {}

    // ── Apps que usan mucha energía ─────────────────────────
    Caption {
        text: !EnergyUsage.loaded ? "Buscando apps que usen mucha energía…"
            : (EnergyUsage.apps.length === 0 ? "Ninguna app está usando mucha energía"
                                            : "Apps que usan mucha energía")
        font.weight: EnergyUsage.apps.length > 0 ? Font.DemiBold : Font.Normal
    }

    Repeater {
        model: EnergyUsage.apps

        Label {
            id: app

            required property var modelData

            width: parent.width
            topPadding: root.ui.px(3)
            bottomPadding: root.ui.px(3)
            text: app.modelData.name
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontBody
            elide: Text.ElideRight
        }
    }

    Separator {}

    MenuItem {
        icon: Theme.systemIcons.settings
        text: "Ajustes de batería…"
        contentColor: Theme.glass.content
        onTriggered: root.run(() => SettingsControl.open("battery"))
    }
}
