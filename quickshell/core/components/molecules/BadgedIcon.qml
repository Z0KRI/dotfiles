// MOLÉCULA: un ícono con la insignia de una app en la esquina de abajo a la
// derecha, como los del portapapeles de macOS: el documento de texto con el
// ícono de Zen encima dice "texto que copiaste en Zen".
//
//   ┌──────┐
//   │  📄  │       el ícono grande: ResultIcon (ícono del tema o glifo)
//   │    ┌─┤
//   └────┤🦊│      la insignia: el ícono de la app, más o menos un 45 %
//        └─┘       del tamaño, encimado y un poco por fuera del borde
//
// Las miniaturas (una foto, una captura) no van como en ResultIcon, enteras y
// chiquitas: llenan el cuadro recortadas, con las esquinas redondas, como
// las de Finder.
//
// Si la insignia no está en tu tema de íconos, no se dibuja: un cuadrito
// vacío en la esquina se ve peor que nada.

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // El ícono grande (ver ResultIcon) y la miniatura, si hay.
    property alias iconName: main.iconName
    property string image: ""
    property alias glyph: main.glyph
    property alias tileColor: main.tileColor
    property alias glyphColor: main.glyphColor

    // El ícono de la app, por nombre del tema ("zen-browser"). "" = sin insignia.
    property string badge: ""

    readonly property string badgePath: root.badge !== "" ? Quickshell.iconPath(root.badge, true) : ""

    implicitWidth: root.ui.px(34)
    implicitHeight: root.ui.px(34)

    readonly property bool showsImage: root.image !== "" && thumbnail.status !== Image.Error

    ResultIcon {
        id: main

        anchors.fill: parent
        // La miniatura la pone el recuadro de abajo.
        image: ""
        visible: !root.showsImage
    }

    ClippingRectangle {
        anchors.fill: parent
        visible: root.showsImage
        radius: Math.round(root.height * 0.22)
        color: Qt.rgba(1, 1, 1, 0.1)

        Image {
            id: thumbnail

            anchors.fill: parent
            source: root.image
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            // Al doble: se ve nítida en pantallas con escala 2, y la foto de
            // 12 MB no se decodifica entera para un cuadro de 34 px.
            sourceSize.width: root.width * 2
            sourceSize.height: root.height * 2
        }
    }

    IconImage {
        // Un poco por fuera del cuadro, como en macOS: así no tapa tanto el
        // ícono de abajo.
        readonly property real size: Math.round(root.width * 0.46)

        x: root.width - size + Math.round(size * 0.18)
        y: root.height - size + Math.round(size * 0.18)
        width: size
        height: size

        visible: root.badgePath !== ""
        source: root.badgePath
        asynchronous: true
    }
}
