// ORGANISMO: mosaico "Reproduciendo" del Centro de control.
// Carátula, título, artista y controles. No sabe de MPRIS: recibe datos.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules

ControlTile {
    id: root

    property string title: ""
    property string subtitle: ""
    property string artUrl: ""
    // Lo que se dibuja si no hay carátula: la nota, o la tele para un video.
    property string artGlyph: Theme.systemIcons.cover.music
    property bool playing: false
    property bool canControl: false
    property bool canGoPrevious: false
    property bool canGoNext: false

    signal previous()
    signal toggle()
    signal next()

    padding: root.ui.px(16)

    // Carátula, o su glifo si no hay. Se decodifica a 64 px, lo mismo que pide
    // la isla plegada: las dos comparten la misma copia en la caché.
    CoverArt {
        id: art

        anchors.top: parent.top
        anchors.left: parent.left
        width: root.ui.px(44)
        height: root.ui.px(44)
        radius: root.ui.px(11)

        source: root.artUrl
        glyph: root.artGlyph
        glyphSize: root.ui.px(20)
        color: Theme.glass.control
        glyphColor: Theme.glass.contentMuted
    }

    Column {
        anchors.top: art.bottom
        anchors.topMargin: root.ui.px(8)
        anchors.left: parent.left
        anchors.right: parent.right

        Label {
            width: parent.width
            text: root.title
            color: Theme.glass.content
            font.pixelSize: root.ui.font.small + 2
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

    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.ui.px(20)

        MediaButton {
            icon: Theme.systemIcons.transport.previous
            size: root.ui.px(22)
            enabled: root.canGoPrevious
            onClicked: root.previous()
        }

        MediaButton {
            icon: root.playing ? Theme.systemIcons.transport.pause : Theme.systemIcons.transport.play
            size: root.ui.px(26)
            enabled: root.canControl
            onClicked: root.toggle()
        }

        MediaButton {
            icon: Theme.systemIcons.transport.next
            size: root.ui.px(22)
            enabled: root.canGoNext
            onClicked: root.next()
        }
    }

    // Botón de los controles: solo ícono, con rebote al presionarlo.
    component MediaButton: Item {
        // Sus propias medidas: un componente en línea no ve las del archivo.
        readonly property Metrics ui: Theme.metrics(Screen.width)

        id: button

        property string icon: ""
        property int size: ui.px(16)

        signal clicked()

        width: button.size + ui.px(8)
        height: button.size + ui.px(8)
        opacity: button.enabled ? 1 : 0.35
        scale: tap.pressed ? 0.85 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion.duration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.motion.spring
            }
        }

        Icon {
            anchors.centerIn: parent
            icon: button.icon
            size: button.size
            color: Theme.glass.content
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: tap
            onTapped: button.clicked()
        }
    }
}