// MOLÉCULA: una fila de un grupo de Ajustes.
//   - Izquierda: cuadrito de color (icon + tint) o un ícono simple (glyph),
//     título y, opcional, subtítulo.
//   - Derecha: un valor en gris (value) y lo que le pongas dentro: un
//     interruptor, un botón, un deslizador...
//   - Con `navigates` lleva la flecha › y toda la fila es clicable.
//   - `indent` deja el hueco del ícono aunque no haya ícono, para que en una
//     lista donde solo algunas filas lo llevan (la palomita de la red
//     conectada) todos los títulos queden alineados.
//   - `dot` pone un punto de color antes del subtítulo ("● Conectada").
//   - `hovered` dice si el ratón está encima, sea clicable o no: sirve para
//     enseñar un botón solo al pasar por la fila.
//
// La línea divisoria la dibuja la propia fila, arriba, solo si NO es la
// primera de su grupo. "¿Soy la primera?" se responde con y > 0: en una Column
// la primera fila visible siempre queda en y = 0, aunque haya filas ocultas
// antes. Así el grupo no tiene que llevar la cuenta de nada.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias accessory: trailing.data

    property string icon: ""
    property color tint: Theme.colors.accent
    property string iconFamily: Theme.font.icon
    property color iconColor: "white"
    property string image: ""
    property string glyph: ""
    property string glyphFamily: Theme.font.icon

    property string title: ""
    property string subtitle: ""
    property string value: ""

    property bool indent: false
    property color dot: "transparent"
    readonly property bool hovered: anyHover.hovered

    property bool navigates: false
    property bool clickable: root.navigates

    signal activated()

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(400)
    // Lo que mida más: el texto o lo de la derecha (ej. chips en dos renglones).
    implicitHeight: Math.max(root.ui.window.rowHeight, texts.implicitHeight + root.ui.px(18), trailing.implicitHeight + root.ui.px(16))
    opacity: root.enabled ? 1 : 0.45

    readonly property bool hasIcon: root.icon !== "" || root.glyph !== ""
    readonly property bool hasLeading: root.hasIcon || root.indent
    readonly property real textLeft: root.hasLeading ? leading.x + leading.width + root.ui.px(10) : root.ui.px(12)

    Rectangle {
        anchors.fill: parent
        color: root.clickable && hover.hovered ? Theme.window.hover : "transparent"
    }

    Rectangle {
        visible: root.y > 0
        x: root.textLeft
        width: root.width - x
        height: 1
        color: Theme.window.separator
    }

    Item {
        id: leading

        visible: root.hasIcon
        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter
        width: root.ui.px(24)
        height: root.ui.px(24)

        SymbolTile {
            anchors.centerIn: parent
            visible: root.icon !== "" || root.image !== ""
            size: root.ui.px(24)
            icon: root.icon
            image: root.image
            tint: root.tint
            iconColor: root.iconColor
            fontFamily: root.iconFamily
        }

        Icon {
            anchors.centerIn: parent
            visible: root.icon === "" && root.glyph !== ""
            icon: root.glyph
            size: root.ui.px(16)
            color: Theme.window.textMuted
            font.family: root.glyphFamily
        }
    }

    Column {
        id: texts

        anchors.left: parent.left
        anchors.leftMargin: root.textLeft
        anchors.right: trailing.left
        anchors.rightMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(2)

        Label {
            id: titleLabel

            width: parent.width
            text: root.title
            color: Theme.window.text
            font.pixelSize: root.ui.window.fontBody
        }

        Item {
            width: parent.width
            height: caption.implicitHeight
            visible: root.subtitle !== ""

            Rectangle {
                id: statusDot

                visible: root.dot.a > 0
                anchors.verticalCenter: parent.verticalCenter
                width: root.ui.px(8)
                height: root.ui.px(8)
                radius: root.ui.px(4)
                color: root.dot
            }

            Label {
                id: caption

                x: statusDot.visible ? statusDot.width + root.ui.px(5) : 0
                width: parent.width - x
                text: root.subtitle
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
                wrapMode: Text.WordWrap
                maximumLineCount: 3
            }
        }
    }

    // Lo de la derecha. Un RowLayout centra en vertical a cada hijo por su
    // cuenta, así no importa si es un interruptor de 20 px o un botón de 26.
    RowLayout {
        id: trailing

        anchors.right: chevron.visible ? chevron.left : parent.right
        anchors.rightMargin: chevron.visible ? root.ui.px(6) : root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(8)

        Label {
            visible: root.value !== ""
            text: root.value
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontBody
            // Un valor largo se recorta con "…" en vez de pisar el título. Si
            // el título también es largo, al valor le queda media fila.
            Layout.maximumWidth: Math.max(root.width / 2,
                root.width - root.textLeft - titleLabel.implicitWidth - root.ui.px(24)
                - (chevron.visible ? chevron.width + root.ui.px(6) : 0))
        }
    }

    Icon {
        id: chevron

        visible: root.navigates
        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        icon: Theme.systemIcons.chevronRight
        size: root.ui.px(13)
        color: Theme.window.textMuted
    }

    HoverHandler {
        id: hover
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
    }

    HoverHandler {
        id: anyHover
    }

    TapHandler {
        enabled: root.clickable
        onTapped: root.activated()
    }
}
