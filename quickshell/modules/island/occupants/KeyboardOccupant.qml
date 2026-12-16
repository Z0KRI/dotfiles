// Tus teclados Bluetooth en la isla (el Apple o cualquier otro), como en el
// iPhone y la Mac:
//   - al conectarlo, su nombre y su batería un momento;
//   - cuando se queda sin batería (20 % y otra vez 10 %), el aviso.
// Los de cable o receptor no avisan: no hay "conexión" que anunciar, y su
// batería, si la tienen, no llega por Bluetooth.
//
// La batería va DIBUJADA, la misma del iPhone y la de la laptop: el
// porcentaje del color del estado y al lado la batería llenándose. De un
// teclado tampoco se sabe si tiene modo de ahorro —eso no existe en un
// teclado—, así que el color distingue cargando (verde), poca (ámbar) y al
// límite (rojo).
//
// Se va solo. Va con la misma prioridad que los AirPods (70): por encima del
// volumen y del brillo, por debajo de las notificaciones. Se ve igual que el
// del iPhone (DevicePeek) y su ancho sigue al texto con la misma cuenta
// (PeekWidth).

import QtQuick
import qs.domain.island
import qs.core.theme
import qs.core.components.molecules
import qs.core.utils
import qs.domain.keyboard

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "keyboard"
    priority: 70

    // De acompañante, en la pastilla de la derecha: el teclado.
    compactGlyph: Theme.systemIcons.device.keyboard

    ephemeral: true
    timeout: 3200

    contentHeight: root.ui.island.closedHeight

    // "arrived" al conectarse, "low" al quedarse sin batería.
    property string reason: "arrived"
    property var keyboard: null

    function show(reason, keyboard): void {
        root.reason = reason;
        root.keyboard = keyboard;
        root.poke();
    }

    Connections {
        target: Keyboards

        function onArrived(keyboard) {
            root.show("arrived", keyboard);
        }

        function onLowBattery(keyboard) {
            root.show("low", keyboard);
        }

        // La batería llega un poco después de conectarse (UPower tarda en
        // leerla): el aviso de conexión se queda lo suyo para que se alcance
        // a ver.
        function onBluetoothChanged() {
            if (root.active && root.reason === "arrived" && root.battery >= 0)
                root.poke();
        }
    }

    // Lo de ahora, no lo del momento del aviso: si la batería llegó después,
    // ya sale.
    readonly property var live: root.keyboard
        ? (Keyboards.bluetooth.find(k => k.address === root.keyboard.address) ?? root.keyboard)
        : null

    readonly property real battery: root.live ? root.live.battery : -1
    readonly property bool charging: root.live ? root.live.charging : false
    readonly property bool hasBattery: root.battery >= 0

    readonly property string title: root.reason === "low"
        ? "Queda poca batería"
        : (root.live ? root.live.name : "Teclado")

    readonly property string detailText: root.hasBattery
        ? Math.round(root.battery * 100) + "%"
        : "Conectado"

    PeekWidth {
        id: measure
        ui: root.ui
        title: root.title
        detailText: root.detailText
        detailMeter: root.hasBattery
    }

    contentWidth: measure.width

    view: Component {
        DevicePeek {
            anchors.fill: parent
            glyph: Theme.systemIcons.device.keyboard
            title: root.title
            detailText: root.detailText

            // La batería dibujada, la misma del iPhone y la de la laptop. Se
            // va del triángulo de aviso a propósito: el título ya dice
            // "Queda poca batería", y el ámbar del nivel lo repite sin
            // gastar sitio. Dos señales de lo mismo era una de más.
            meterLevel: root.hasBattery ? root.battery : -1
            meterCharging: root.charging

            dim: !root.hasBattery
        }
    }
}