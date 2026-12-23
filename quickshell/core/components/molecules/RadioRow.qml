// MOLÉCULA: una opción de "elige una" con su botón redondo a la izquierda, como
// las de los diálogos de macOS: título y, debajo, qué pasa si la eliges.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string title: ""
    property string subtitle: ""
    property bool checked: false

    signal chosen()

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(400)
    implicitHeight: texts.implicitHeight + root.ui.px(16)
    opacity: root.enabled ? 1 : 0.45

    Rectangle {
        id: dot

        x: root.ui.px(12)
        y: texts.y + root.ui.px(1)
        width: root.ui.px(15)
        height: width
        radius: width / 2
        color: root.checked ? Theme.colors.accent : Theme.window.control
        border.width: root.checked ? 0 : 1
        border.color: Theme.window.controlBorder

        Rectangle {
            anchors.centerIn: parent
            visible: root.checked
            width: root.ui.px(6)
            height: width
            radius: width / 2
            color: "white"
        }
    }

    Column {
        id: texts

        anchors.left: dot.right
        anchors.leftMargin: root.ui.px(8)
        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(2)

        Label {
            width: parent.width
            text: root.title
            color: Theme.window.text
            font.pixelSize: root.ui.window.fontBody
        }

        Label {
            width: parent.width
            visible: root.subtitle !== ""
            wrapMode: Text.WordWrap
            text: root.subtitle
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption
        }
    }

    TapHandler {
        onTapped: root.chosen()
    }
}
