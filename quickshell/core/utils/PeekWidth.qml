// UTILIDAD: cuánto tiene que medir la isla para un DevicePeek, con el texto
// completo: los márgenes, el ícono, el título, el detalle y las alas de la
// isla. Entre el ancho mínimo de la isla y un tope; más allá, el título se
// corta con "…" en la vista.
//
// Va aparte de la vista porque el ocupante necesita el ancho ANTES de que la
// vista exista: la isla se dimensiona con él y luego carga lo de adentro.
//
// No es un singleton: cada ocupante lleva el suyo, con su propio texto.

import QtQuick
import qs.core.theme

QtObject {
    id: root

    property string title: ""
    property string detailText: ""
    property bool hasDetailIcon: false

    // El detalle lleva la batería dibujada, que ocupa más que un glifo.
    property bool detailMeter: false

    // O el aro de los AirPods, que va solo y sin texto al lado.
    property bool detailRing: false

    // El lado del cuadro del glifo de la izquierda (los AirPods lo agrandan).
    property int glyphSize: root.ui.island.peekGlyph

    // Las medidas con que se cuenta: las del ocupante que lo usa (ver
    // Metrics.qml). Si nadie las pasa, las de diseño.
    property Metrics ui: Theme.metrics(0)

    // Mide con la misma fuente que DevicePeek: el título en seminegrita.
    property TextMetrics _title: TextMetrics {
        font.family: Theme.font.ui
        font.pixelSize: root.ui.island.peekText
        font.weight: Font.DemiBold
        text: root.title
    }

    property TextMetrics _detail: TextMetrics {
        font.family: Theme.font.ui
        font.pixelSize: root.ui.island.peekText
        text: root.detailText
    }

    readonly property int width: {
        const mark = root.detailRing
            ? Theme.ringSize(root.ui.island.peekText)
            : root.detailMeter
            ? Theme.meterSpan(root.ui.island.peekText)
            : root.hasDetailIcon ? root.ui.island.peekGlyph : 0;

        const detail = (mark > 0 ? mark + root.ui.island.peekIconGap : 0)
                       + root._detail.advanceWidth;
        const inner = root.ui.island.peekEdge + root.glyphSize + root.ui.island.peekGap
                      + root._title.advanceWidth + root.ui.island.peekSplit
                      + detail + root.ui.island.peekEdge;
        const total = Math.ceil(inner) + root.ui.island.closedTopRadius * 2;   // las alas

        return Math.max(root.ui.island.minWidth, Math.min(root.ui.island.peekMaxWidth, total));
    }
}
