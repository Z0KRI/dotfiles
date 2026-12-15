// ORGANISMO: el encabezado de una sección de Ajustes (Wi-Fi, Bluetooth...):
// cuadrito grande, título, una descripción corta y, si hace falta, el
// interruptor principal de la sección a la derecha.
//
// Lo que le pongas dentro (filas de Ajustes) va debajo, en la misma tarjeta,
// separado por una línea: así va la red conectada en Wi-Fi, como en macOS.
// Sin nada dentro (o con todo oculto) es el encabezado de siempre.

import QtQuick
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms

ClippingRectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias rows: extra.data

    property string icon: ""
    property color tint: Theme.colors.accent
    property string iconFamily: Theme.font.icon
    property string title: ""
    property string description: ""

    property bool showSwitch: false
    property bool checked: false

    signal toggled()

    readonly property bool hasRows: extra.implicitHeight > 0

    width: parent ? parent.width : implicitWidth
    implicitHeight: header.height + (root.hasRows ? extra.implicitHeight + 1 : 0)
    radius: root.ui.window.radius
    color: Theme.window.group
    border.width: 1
    border.color: Theme.window.groupBorder
    contentUnderBorder: true

    Item {
        id: header

        width: parent.width
        height: Math.max(root.ui.px(64), texts.implicitHeight + root.ui.px(28))

        SymbolTile {
            id: tile

            anchors.left: parent.left
            anchors.leftMargin: root.ui.px(14)
            anchors.verticalCenter: parent.verticalCenter
            size: root.ui.px(40)
            icon: root.icon
            tint: root.tint
            fontFamily: root.iconFamily
        }

        Column {
            id: texts

            anchors.left: tile.right
            anchors.leftMargin: root.ui.px(12)
            anchors.right: toggle.visible ? toggle.left : parent.right
            anchors.rightMargin: root.ui.px(14)
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.ui.px(3)

            Label {
                width: parent.width
                text: root.title
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                visible: root.description !== ""
                text: root.description
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption + 1
                wrapMode: Text.WordWrap
            }
        }

        ToggleSwitch {
            id: toggle

            visible: root.showSwitch
            anchors.right: parent.right
            anchors.rightMargin: root.ui.px(14)
            anchors.verticalCenter: parent.verticalCenter
            checked: root.checked
            onToggled: root.toggled()
        }
    }

    Rectangle {
        visible: root.hasRows
        x: root.ui.px(14)
        y: header.height
        width: parent.width - root.ui.px(28)
        height: 1
        color: Theme.window.separator
    }

    Column {
        id: extra

        y: header.height + 1
        width: parent.width
    }
}
