// La batería de la laptop en la isla, como en la Mac:
//   - al conectar el cargador, el porcentaje y lo que falta para llenarse;
//   - al bajar del 20 %, del 10 % y del 5 %, el aviso en rojo.
//
// Se va solo. Va por encima de los AirPods y del teclado (75 contra 70): si
// los conectas con la laptop al 5 %, el aviso que importa es el de la batería.
// Por debajo de las notificaciones y de una llamada.
//
// Se ve igual que el aviso de un teclado o de los AirPods (DevicePeek), y su
// ancho sigue al texto con la misma cuenta (PeekWidth).
//
// En una computadora de escritorio no existe: `Battery.present` es falso y
// nunca se activa. Los mismos dotfiles sirven en las dos máquinas.

import QtQuick
import qs.domain.island
import qs.core.theme
import qs.core.components.molecules
import qs.core.utils
import qs.domain.power

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "battery"
    priority: 75

    // De acompañante, en la pastilla de la derecha: el mismo que enseña
    // entera, el nivel o el aviso.
    compactGlyph: root.detailIcon

    ephemeral: true

    // El aviso de poca batería se queda más: es una decisión ("ve por el
    // cargador"), no un dato de paso como el del enchufe.
    timeout: root.reason === "low" ? 4600 : 3000

    contentHeight: root.ui.island.closedHeight

    // "charger" al enchufarla, "low" al quedarse sin batería.
    property string reason: "charger"

    // El umbral que disparó el último aviso, para el texto.
    property real threshold: 0

    function show(reason, threshold): void {
        if (!Battery.present)
            return;

        root.reason = reason;
        root.threshold = threshold;
        root.poke();
    }

    Connections {
        target: Battery

        function onChargerConnected() {
            root.show("charger", 0);
        }

        function onLow(threshold) {
            root.show("low", threshold);
        }

        // Recién enchufada, UPower todavía no sabe cuánto falta para llenarse:
        // necesita unos minutos de medición. Cuando el dato llega, el aviso se
        // queda lo suyo para que se alcance a leer con el tiempo puesto.
        function onRemainingChanged() {
            if (root.active && root.reason === "charger" && Battery.remaining !== "")
                root.poke();
        }
    }

    // ── lo que enseña ─────────────────────────────────────────────

    readonly property bool alert: root.reason === "low" && !Battery.plugged

    readonly property string title: {
        if (root.reason === "low")
            return "Queda poca batería";
        if (Battery.full)
            return "Batería cargada";
        return "Conectada al cargador";
    }

    // En el aviso de poca batería, el triángulo; enchufada, el rayo; y si no,
    // el nivel. Lo decide Theme, que es quien sabe de glifos.
    readonly property string detailIcon: {
        if (Battery.level < 0)
            return "";
        if (root.alert)
            return Theme.systemIcons.batteryLevel.warning;
        return Theme.batteryIcon(Battery.level, Battery.charging);
    }

    // Enchufada: el porcentaje y, si UPower ya lo estimó, lo que falta.
    // En el aviso: solo el porcentaje, que es lo único que hay que leer.
    readonly property string detailText: {
        if (Battery.percent < 0)
            return "";

        const percent = Battery.percent + "%";

        if (root.reason === "charger" && !Battery.full && Battery.remaining !== "")
            return percent + " · " + Battery.remaining;

        return percent;
    }

    PeekWidth {
        id: measure
        ui: root.ui
        title: root.title
        detailText: root.detailText
        hasDetailIcon: root.detailIcon !== ""
    }

    contentWidth: measure.width

    view: Component {
        DevicePeek {
            anchors.fill: parent
            glyph: Theme.systemIcons.device.laptop
            title: root.title
            detailIcon: root.detailIcon
            detailText: root.detailText
            alert: root.alert
            dim: Battery.percent < 0
        }
    }
}