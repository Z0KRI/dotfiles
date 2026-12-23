// MOLÉCULA: la fila de una persona en Ajustes: su foto redonda, el nombre,
// qué es y, a la derecha, lo que le pongas dentro (la ⓘ). La línea de arriba
// sale solo si no es la primera, igual que en SettingsRow.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias accessory: trailing.data

    property string picture: ""
    property string title: ""
    property string subtitle: ""

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(400)
    implicitHeight: root.ui.px(52)

    Rectangle {
        visible: root.y > 0
        x: root.ui.px(12)
        width: root.width - root.ui.px(24)
        height: 1
        color: Theme.window.separator
    }

    Avatar {
        id: avatar

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        size: root.ui.px(32)
        name: root.title
        source: root.picture !== "" ? "file://" + root.picture : ""
    }

    Column {
        anchors.left: avatar.right
        anchors.leftMargin: root.ui.px(10)
        anchors.right: trailing.left
        anchors.rightMargin: root.ui.px(10)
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
            text: root.subtitle
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption
        }
    }

    RowLayout {
        id: trailing

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(8)
    }
}
