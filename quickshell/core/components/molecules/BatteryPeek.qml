// MOLÉCULA: el aviso de batería de la isla, con la forma que tiene en iOS.
//
// Dos caras, y la diferencia no es decorativa:
//
//   Cargando — una línea. "Cargando" a la izquierda, y a la derecha el
//   porcentaje con la batería. Es un dato de paso: lo miras y sigues.
//
//   Poca batería — dos líneas y una cápsula de color. "20% de batería" y
//   debajo, en el color del estado, qué está pasando con el ahorro. Es una
//   decisión que te están pidiendo, y por eso ocupa más y grita más.
//
// El color sale de Theme.batteryTint, que es quien sabe el orden: el ahorro
// manda sobre el nivel crítico y el crítico sobre el cargador.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string title: ""

    // Vacío = una sola línea, y entonces manda el porcentaje de la derecha.
    property string subtitle: ""

    property string percentText: ""

    property real level: 0
    property bool charging: false
    property bool saving: false

    readonly property bool twoLine: root.subtitle !== ""
    readonly property color tint: Theme.batteryTint(root.level, root.charging, root.saving)

    // ── el texto ──
    Column {
        anchors.left: parent.left
        anchors.leftMargin: root.twoLine ? root.ui.island.alertEdge : root.ui.island.peekEdge
        anchors.right: meter.left
        anchors.rightMargin: root.ui.island.peekSplit
        anchors.verticalCenter: parent.verticalCenter

        spacing: root.ui.px(2)

        Label {
            width: parent.width

            text: root.title
            elide: Text.ElideRight
            color: Theme.island.fg

            font.pixelSize: root.twoLine ? root.ui.island.alertTitle : root.ui.island.peekText
            font.weight: Font.DemiBold
        }

        Label {
            width: parent.width
            visible: root.twoLine

            text: root.subtitle
            elide: Text.ElideRight

            // La segunda línea va del color del estado: es la que dice por
            // qué te están avisando.
            color: root.tint

            font.pixelSize: root.ui.island.alertSubtitle
            font.weight: Font.DemiBold
        }
    }

    // ── la batería ──
    Item {
        id: meter

        anchors.right: parent.right
        anchors.rightMargin: root.twoLine ? root.ui.px(10) : root.ui.island.peekEdge
        anchors.verticalCenter: parent.verticalCenter

        width: root.twoLine ? badge.width : (percent.width + root.ui.island.peekIconGap + small.width)
        height: root.twoLine ? badge.height : small.height

        // Con dos líneas: la cápsula de color con la batería en negativo.
        Rectangle {
            id: badge

            visible: root.twoLine

            width: root.ui.island.badgeWidth
            height: root.ui.island.badgeHeight

            // Casi una cápsula, como la de iOS, pero no del todo: con el
            // radio exacto a la mitad se vuelve un óvalo y pierde el aire de
            // botón que tiene la de verdad.
            radius: Math.round(height * 0.42)
            color: root.tint

            BatteryMeter {
                anchors.centerIn: parent

                level: root.level
                tint: root.tint
                surface: Theme.island.bg
                inverted: true

                bodyWidth: root.ui.island.meterWidth
                bodyHeight: root.ui.island.meterHeight
                nub: root.ui.island.meterNub
            }
        }

        // Con una línea: el porcentaje y la batería, los dos del color del
        // estado.
        Label {
            id: percent

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            visible: !root.twoLine && root.percentText !== ""
            text: root.percentText
            color: root.tint

            font.pixelSize: root.ui.island.peekText
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        BatteryMeter {
            id: small

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            visible: !root.twoLine

            level: root.level
            tint: root.tint
            surface: Theme.island.bg

            bodyWidth: root.ui.island.meterWidth
            bodyHeight: root.ui.island.meterHeight
            nub: root.ui.island.meterNub
        }
    }
}
