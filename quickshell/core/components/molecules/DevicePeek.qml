// MOLÉCULA: el aviso de una línea de un aparato en la isla plegada: su ícono
// y su nombre a la izquierda; a la derecha, un detalle con ícono (la batería,
// el modo de ruido) o solo texto ("Conectados"). Lo usan los AirPods, los
// teclados y el iPhone.
//
// El detalle puede ser una batería DIBUJADA en vez de un glifo: con
// `meterLevel`, el porcentaje se pinta del color del estado y al lado va la
// batería llenándose, como en el aviso de la batería de la laptop. Entonces
// el orden se invierte —primero el número, después la batería—, que es como
// lo pone iOS. Para que otro aparato lo use basta pasarle su nivel.
//
// Las medidas son Theme.island.peek*: las mismas con que PeekWidth calcula
// el ancho de la isla, así el texto cabe justo.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string glyph: ""

    // Si se da, se dibuja ESTO a la izquierda en vez del glifo de fuente: lo
    // usan los AirPods: su glifo va en un cuadro mayor y alterna con el giro
    // del iPhone (AirPodsGlyph).
    property Component glyphItem: null

    // El lado del cuadro del glifo. Por defecto el de un glifo normal; los
    // AirPods lo piden un poco mayor, que su silueta tiene más detalle y en
    // el iPhone también sale más grande que un ícono de aparato.
    property int glyphSize: root.ui.island.peekGlyph

    property string title: ""
    property string detailIcon: ""
    property string detailText: ""

    // En rojo: la batería se está acabando.
    property bool alert: false
    // Lo de la derecha, tenue: no hay dato todavía ("Conectados").
    property bool dim: false

    // De 0 a 1 para dibujar la batería; por debajo de 0, el glifo de siempre.
    property real meterLevel: -1
    property bool meterCharging: false

    // Lo mismo pero en ARO (los AirPods). Manda sobre la batería horizontal:
    // un aparato es de una forma o de la otra, no de las dos.
    property real ringLevel: -1
    property bool ringCharging: false

    readonly property bool hasRing: root.ringLevel >= 0
    readonly property bool hasMeter: !root.hasRing && root.meterLevel >= 0

    // Con batería (aro o barra) manda el tinte, que ya sabe de verde, ámbar y
    // rojo. Sin ella, lo de siempre. El modo de ahorro va en falso: de un
    // aparato ajeno no se sabe, y no se inventa.
    readonly property color detailColor: root.hasRing
        ? Theme.batteryTint(root.ringLevel, root.ringCharging, false)
        : root.hasMeter
        ? Theme.batteryTint(root.meterLevel, root.meterCharging, false)
        : root.alert ? Theme.colors.error
        : root.dim ? Theme.island.muted
        : Theme.island.fg

    Item {
        id: glyphIcon

        anchors.left: parent.left
        anchors.leftMargin: root.ui.island.peekEdge
        anchors.verticalCenter: parent.verticalCenter

        width: root.glyphSize
        height: root.glyphSize

        // El glifo de fuente de siempre…
        Icon {
            anchors.fill: parent
            visible: root.glyphItem === null
            icon: root.glyph
            size: root.ui.island.peekGlyph
            color: Theme.island.fg
        }

        // …o la silueta que le pasen (los AirPods).
        Loader {
            anchors.fill: parent
            active: root.glyphItem !== null
            sourceComponent: root.glyphItem
        }
    }

    Label {
        anchors.left: glyphIcon.right
        anchors.leftMargin: root.ui.island.peekGap
        anchors.right: detail.left
        anchors.rightMargin: root.ui.island.peekSplit
        anchors.verticalCenter: parent.verticalCenter

        text: root.title
        elide: Text.ElideRight
        color: Theme.island.fg
        font.pixelSize: root.ui.island.peekText
        font.weight: Font.DemiBold
    }

    Row {
        id: detail

        anchors.right: parent.right
        anchors.rightMargin: root.ui.island.peekEdge
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.island.peekIconGap

        // En una sola fila; el orden lo decide la visibilidad, que Row salta
        // lo que no se ve:
        //   modo de ruido  →  "ícono  texto"
        //   AirPods        →  "aro  80%"      (el aro primero, como en iOS)
        //   batería barra  →  "85%  batería"  (el número primero)
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.hasMeter && !root.hasRing && root.detailIcon !== ""
            width: root.ui.island.peekGlyph
            size: root.ui.island.peekGlyph
            icon: root.detailIcon
            color: root.detailColor
        }

        RingMeter {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasRing

            level: root.ringLevel
            tint: root.detailColor

            // El mismo tamaño de letra que manda en todo el aviso, para que
            // el aro crezca con él.
            fontSize: root.ui.island.peekText
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.detailText !== ""
            text: root.detailText
            color: root.detailColor
            font.pixelSize: root.ui.island.peekText
            font.features: { "tnum": 1 }
        }

        BatteryMeter {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasMeter

            // Que esté cargando lo dice el color (verde), no un rayo dentro:
            // con el 10 % de relleno, un rayo encima del hueco oscuro no se
            // vería. `meterCharging` entra igual, pero por el tinte.
            level: root.meterLevel
            tint: root.detailColor
            surface: Theme.island.bg

            // La misma letra que el porcentaje de al lado: crecen juntos.
            fontSize: root.ui.island.peekText
        }
    }
}
