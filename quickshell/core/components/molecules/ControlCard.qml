// MOLÉCULA: tarjeta grande del Centro de control (ej. No molestar).
// Círculo arriba; título y estado abajo. Tocar cualquier parte cambia el estado.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Surface {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false

    signal toggled()

    implicitWidth: root.ui.px(150)
    implicitHeight: root.ui.px(130)
    radius: root.ui.glass.tileRadius
    border.width: 1
    border.color: Theme.glass.border
    color: hover.hovered ? Theme.glass.tileHover : Theme.glass.tile
    scale: tap.pressed ? 0.97 : 1

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Theme.motion.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.motion.spring
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: root.ui.px(16)
        width: root.ui.px(44)
        height: root.ui.px(44)
        radius: width / 2
        color: root.active ? Theme.glass.controlOn : Theme.glass.control

        Behavior on color {
            ColorAnimation { duration: Theme.motion.duration }
        }

        Icon {
            anchors.centerIn: parent
            icon: root.icon
            size: Math.round(parent.width * 0.55)
            color: root.active ? Theme.colors.accent : Theme.glass.content
        }
    }

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.ui.px(16)

        Label {
            width: parent.width
            text: root.title
            color: Theme.glass.content
            font.pixelSize: root.ui.font.normal
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Label {
            width: parent.width
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.font.small
            elide: Text.ElideRight
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        onTapped: root.toggled()
    }
}