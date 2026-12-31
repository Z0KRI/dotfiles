// La batería de la laptop en la isla, con la forma que tiene en el iPhone:
//
//   - al conectar el cargador, una línea: "Cargando", el porcentaje y la
//     batería llenándose;
//   - al bajar del 20 %, del 10 % y del 5 %, un aviso de dos líneas, más
//     alto y más redondo, con la cápsula de color a la derecha.
//
// Que sean dos formas distintas no es capricho: lo del cargador es un dato
// de paso, lo miras y sigues; lo de la poca batería es una decisión que te
// están pidiendo, y por eso ocupa más sitio y lleva color.
//
// El color lo decide Theme.batteryTint, y su regla es la de iOS: el modo de
// ahorro manda sobre todo y el nivel crítico manda sobre el cargador. Se ve
// en el propio teléfono: al 2 % cargando con ahorro sale ámbar, y al 3 %
// cargando sin ahorro sale rojo.
//
// Se va solo. Va por encima de los AirPods y del teclado (75 contra 70): si
// los conectas con la laptop al 5 %, el aviso que importa es el de la
// batería. Por debajo de las notificaciones y de una llamada.
//
// En una computadora de escritorio no existe: `Battery.present` es falso y
// nunca se activa. Los mismos dotfiles sirven en las dos máquinas.

import QtQuick
import qs.domain.island
import qs.core.theme
import qs.core.components.molecules
import qs.domain.power

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "battery"
    priority: 75

    // De acompañante, en la pastilla de la derecha: el nivel, o el aviso.
    compactGlyph: Battery.level < 0
        ? ""
        : (root.alert ? Theme.systemIcons.batteryLevel.warning
                      : Theme.batteryIcon(Battery.level, Battery.charging))

    ephemeral: true

    // El aviso de poca batería se queda más: es una decisión ("ve por el
    // cargador"), no un dato de paso como el del enchufe.
    timeout: root.alert ? 4600 : 3000

    // "charger" al enchufarla, "low" al quedarse sin batería.
    property string reason: "charger"

    // El umbral que disparó el último aviso, para el texto.
    property real threshold: 0

    readonly property bool alert: root.reason === "low"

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
            if (root.active && !root.alert && Battery.remaining !== "")
                root.poke();
        }
    }

    // ── lo que enseña ─────────────────────────────────────────────

    readonly property string title: {
        if (root.alert)
            return Battery.percent + "% de batería";
        if (BatteryHealth.held)
            return "Carga en espera";
        if (Battery.full)
            return "Batería cargada";
        return "Cargando";
    }

    // La segunda línea solo existe en el aviso, y dice qué pasa con el
    // ahorro: si ya está puesto, o que es el momento de ponerlo. En iOS esa
    // línea es la que cambia de color, y aquí también.
    readonly property string subtitle: {
        if (!root.alert)
            return "";
        if (Battery.saving)
            return "Modo de ahorro activado";
        return "Conecta el cargador";
    }

    // Con el cargador: el porcentaje y, si UPower ya lo estimó, lo que falta.
    readonly property string percentText: {
        if (Battery.percent < 0)
            return "";

        const percent = Battery.percent + "%";

        if (!root.alert && !Battery.full && !BatteryHealth.limited && Battery.remaining !== "")
            return percent + " · " + Battery.remaining;

        return percent;
    }

    // ── cuánto mide ───────────────────────────────────────────────
    //
    // El aviso es más alto porque lleva dos líneas, y más redondo porque a
    // esa altura el radio de un notch de una línea lo dejaría cuadrado.
    contentHeight: root.alert ? root.ui.island.alertHeight
                              : root.ui.island.closedHeight

    contentBottomRadius: root.alert ? root.ui.island.alertRadius : 0

    // El ancho se mide con el texto, como los demás avisos, pero esta vez a
    // mano: PeekWidth cuenta un ícono y una línea, y aquí hay una cápsula y
    // puede haber dos.
    TextMetrics {
        id: titleWidth

        font.family: Theme.font.ui
        font.pixelSize: root.alert ? root.ui.island.alertTitle : root.ui.island.peekText
        font.weight: Font.DemiBold
        text: root.title
    }

    TextMetrics {
        id: subtitleWidth

        font.family: Theme.font.ui
        font.pixelSize: root.ui.island.alertSubtitle
        font.weight: Font.DemiBold
        text: root.subtitle
    }

    TextMetrics {
        id: percentWidth

        font.family: Theme.font.ui
        font.pixelSize: root.ui.island.peekText
        font.weight: Font.DemiBold
        text: root.percentText
    }

    contentWidth: {
        const text = Math.max(titleWidth.advanceWidth,
                              root.alert ? subtitleWidth.advanceWidth : 0);

        // A la derecha: la cápsula, o el porcentaje con la batería.
        const right = root.alert
            ? root.ui.island.badgeWidth + root.ui.px(10)
            : percentWidth.advanceWidth + root.ui.island.peekIconGap
              + Theme.meterSpan(root.ui.island.peekText)
              + root.ui.island.peekEdge;

        const edge = root.alert ? root.ui.island.alertEdge : root.ui.island.peekEdge;
        const inner = edge + text + root.ui.island.peekSplit + right;

        // Más las alas, que el item de la isla las mide dentro.
        const total = Math.ceil(inner) + root.ui.island.closedTopRadius * 2;

        return Math.max(root.ui.island.minWidth,
                        Math.min(root.ui.island.peekMaxWidth, total));
    }

    view: Component {
        BatteryPeek {
            anchors.fill: parent

            title: root.title
            subtitle: root.subtitle
            percentText: root.percentText

            level: Battery.level
            charging: Battery.charging
            saving: Battery.saving
        }
    }
}
