// ORGANISMO: hoja modal (el "sheet" de macOS). Oscurece la ventana, bloquea
// los clics de atrás y muestra una tarjeta con lo que le pongas dentro, en
// columna. Es la base de ConfirmSheet y de la hoja de emparejamiento.
//
// El bloqueo es un MouseArea que acepta todo: un clic que llega a él ya no
// baja a la página de atrás.
//
// Teclado: al aparecer toma el foco y avisa de Enter y de Escape. Si lo de
// adentro necesita el foco (un campo de texto), que lo pida después.

import QtQuick
import Quickshell.Widgets
import qs.core.theme

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias content: column.data

    property bool shown: false
    property int cardWidth: root.ui.px(360)
    // Una hoja con grupos adentro (los detalles de una red) usa el color del
    // fondo de la ventana, para que los grupos se distingan de la tarjeta.
    property color cardColor: Theme.window.group
    // El aire entre la tarjeta y lo de adentro. Con 0, lo de adentro llega a
    // los bordes (una hoja con su propia barra lateral); la tarjeta recorta
    // sus esquinas redondeadas.
    property int padding: root.ui.px(20)

    signal returnPressed()
    signal escapePressed()

    // Para devolverle el foco a la hoja (por ejemplo, al quitar un campo).
    function focusSheet(): void {
        keys.forceActiveFocus();
    }

    visible: opacity > 0
    opacity: root.shown ? 1 : 0

    Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    onShownChanged: {
        if (root.shown)
            keys.forceActiveFocus();
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.4 : 0.22)

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => wheel.accepted = true
        }
    }

    ClippingRectangle {
        id: card

        anchors.centerIn: parent
        width: root.cardWidth
        height: column.implicitHeight + root.padding * 2
        radius: root.ui.px(16)
        color: root.cardColor
        border.width: 1
        border.color: Theme.window.groupBorder
        contentUnderBorder: true

        scale: root.shown ? 1 : 0.94

        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }

        Behavior on height {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        Column {
            id: column

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.padding
            spacing: root.ui.px(10)
        }
    }

    Item {
        id: keys

        Keys.onReturnPressed: root.returnPressed()
        Keys.onEnterPressed: root.returnPressed()
        Keys.onEscapePressed: root.escapePressed()
    }
}
