// Un aviso de una línea con su botón, arriba del historial:
//
//   ┌─────────────────────────────────────────────┐
//   │ ⏸ Historial en pausa             [Reanudar] │
//   └─────────────────────────────────────────────┘
//
// Lo usa el panel para la pausa y para "¿Borrar todo el historial?" (ese con
// Cancelar y el botón en rojo).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string glyph: ""
    property string text: ""
    property string actionText: ""
    property bool warning: false
    property bool cancellable: true

    signal confirmed()
    signal cancelled()

    width: parent ? parent.width : implicitWidth
    implicitHeight: root.ui.px(36)
    radius: root.ui.px(10)
    color: Qt.rgba(1, 1, 1, 0.07)

    Icon {
        id: lead

        x: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter
        visible: root.glyph !== ""
        icon: root.glyph
        size: root.ui.px(14)
        color: Theme.glass.contentMuted
    }

    Label {
        anchors.left: lead.visible ? lead.right : parent.left
        anchors.leftMargin: lead.visible ? root.ui.px(8) : root.ui.px(12)
        anchors.right: buttons.left
        anchors.rightMargin: root.ui.px(8)
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        color: Theme.glass.content
        font.pixelSize: root.ui.text(12)
        elide: Text.ElideRight
    }

    Row {
        id: buttons

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(6)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(6)

        ChipButton {
            visible: root.cancellable
            text: "Cancelar"
            onClicked: root.cancelled()
        }

        ChipButton {
            text: root.actionText
            warning: root.warning
            onClicked: root.confirmed()
        }
    }
}
