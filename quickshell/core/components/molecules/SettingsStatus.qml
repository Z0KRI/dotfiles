// MOLÉCULA: la cabecera de una tarjeta de estado de Ajustes, como la de
// Actualización de software en macOS: cuadrito de color grande, dos renglones
// y, a la derecha, los botones que le pongas dentro.
//
// Es una SettingsRow más alta. Va aparte porque aquí el ícono manda en la
// tarjeta, y en una fila normal todos deben medir lo mismo.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias actions: buttons.data

    property string icon: ""
    property color tint: Theme.window.tiles.blue
    property string title: ""
    property string subtitle: ""

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(400)
    implicitHeight: root.ui.px(60)

    SymbolTile {
        id: tile

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        size: root.ui.px(36)
        icon: root.icon
        tint: root.tint
    }

    Column {
        anchors.left: tile.right
        anchors.leftMargin: root.ui.px(10)
        anchors.right: buttons.left
        anchors.rightMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(2)

        Label {
            width: parent.width
            text: root.title
            color: Theme.window.text
            font.pixelSize: root.ui.window.fontBody + 1
        }

        Label {
            width: parent.width
            text: root.subtitle
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption + 1
        }
    }

    RowLayout {
        id: buttons

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(8)
    }
}
