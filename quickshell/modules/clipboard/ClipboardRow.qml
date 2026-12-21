// Una fila del historial, como en el portapapeles de macOS Tahoe:
//
//   ┌──────────────────────────────────────────────────┐
//   │ [📄]  git push -u origin main                (⧉) │
//   │   🦊  Comando · Copiado 10:07                    │
//   └──────────────────────────────────────────────────┘
//
//   a la izquierda   qué es (o la miniatura), con la insignia de la app de
//                    la que vino
//   en medio         el texto en una línea y, abajo, "Tipo · Copiado hh:mm"
//   a la derecha     copiar, sin pegar (solo con el ratón encima o elegida)
//
// Con el ratón:
//   un clic          la elige (como en Finder: elegir no es abrir)
//   doble clic       la pega (o la copia, según Ajustes)
//   clic derecho     el menú con todo lo demás (lo dibuja el panel)
//
// No sabe nada del portapapeles: recibe `item` (SearchClipboard.describe) y
// avisa con señales. Qué pasa en cada una lo decide el panel.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    required property var item
    property bool selected: false

    readonly property bool hovered: hover.hovered

    signal picked()
    signal activated()
    signal copyRequested()
    // En coordenadas de la fila; el panel las traduce a las suyas.
    signal menuRequested(real x, real y)

    implicitHeight: root.ui.px(50)
    radius: root.ui.px(12)
    color: root.selected ? Qt.rgba(1, 1, 1, 0.16)
         : root.hovered ? Qt.rgba(1, 1, 1, 0.07)
         : "transparent"

    Behavior on color {
        ColorAnimation { duration: 90 }
    }

    // El glifo de respaldo del cuadro grande, si el tema no trae el ícono.
    readonly property var glyphs: ({
        image: Theme.systemIcons.launcher.image,
        file: Theme.systemIcons.launcher.file,
        link: Theme.systemIcons.launcher.link,
        command: Theme.systemIcons.launcher.command,
        code: Theme.systemIcons.launcher.code,
        text: Theme.systemIcons.launcher.text
    })

    HoverHandler {
        id: hover
    }

    // Uno solo para los tres botones: así el doble clic sabe que los dos
    // clics fueron en la misma fila.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onPressed: mouse => {
            root.picked();
            if (mouse.button === Qt.RightButton)
                root.menuRequested(mouse.x, mouse.y);
        }
        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
                root.activated();
        }
    }

    BadgedIcon {
        id: lead

        x: root.ui.px(9)
        anchors.verticalCenter: parent.verticalCenter
        width: root.ui.px(34)
        height: root.ui.px(34)

        iconName: root.item.icon
        image: root.item.image
        glyph: root.glyphs[root.item.kind] ?? Theme.systemIcons.launcher.text
        tileColor: Qt.rgba(1, 1, 1, 0.14)
        glyphColor: Theme.glass.content
        badge: root.item.badge
    }

    Column {
        anchors.left: lead.right
        anchors.leftMargin: root.ui.px(12)
        anchors.right: copy.visible ? copy.left : parent.right
        anchors.rightMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.ui.px(2)

        Label {
            width: parent.width
            text: root.item.title
            color: Theme.glass.content
            font.family: root.item.mono ? Theme.font.mono : Theme.font.ui
            font.pixelSize: root.ui.text(13)
            font.weight: Font.Medium
            elide: root.item.kind === "file" ? Text.ElideMiddle : Text.ElideRight
            maximumLineCount: 1
        }

        Label {
            width: parent.width
            visible: text !== ""
            text: root.item.subtitle
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.text(11)
            elide: Text.ElideRight
        }
    }

    // Copiar sin pegar. Al tocarlo se vuelve palomita un momento: así sabes
    // que pasó algo aunque la fila no se mueva todavía.
    GlassCircleButton {
        id: copy

        property bool done: false

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(10)
        anchors.verticalCenter: parent.verticalCenter
        width: root.ui.px(26)
        height: root.ui.px(26)

        visible: root.hovered || root.selected || copy.done
        icon: copy.done ? Theme.systemIcons.clipboard.copied : Theme.systemIcons.clipboard.copy
        iconSize: root.ui.px(12)

        onClicked: {
            root.copyRequested();
            copy.done = true;
            copiedTimer.restart();
        }

        Timer {
            id: copiedTimer
            interval: 1200
            onTriggered: copy.done = false
        }
    }
}
