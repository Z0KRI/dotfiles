// MOLÉCULA: una tarjeta vertical con su nombre debajo. Es la de Mission
// Control (un escritorio) y la del selector de fondos (un fondo).
//
//   la tarjeta   una imagen que la llena (recortada, no estirada) y, encima,
//                lo que pongas entre las llaves (las ventanas de un escritorio)
//   el nombre    una pastilla debajo
//
// Elegida (`chosen`): borde azul con un halo, y la pastilla en blanco con
// texto negro. No sabe qué es: solo avisa con `clicked`.
//
// (En este comentario no van llaves de verdad: el escáner de Quickshell deja
// de leer los import en la primera línea que tenga una.)

import QtQuick
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    default property alias content: overlay.data

    property string source: ""
    property string label: ""
    property bool chosen: false

    // Mientras arrastras algo encima (Mission Control): borde de acento.
    property bool dropTarget: false

    signal clicked()

    readonly property bool hovered: hover.hovered

    implicitWidth: root.ui.frame.cardWidth
    implicitHeight: root.ui.frame.cardHeight + root.ui.px(10) + root.ui.frame.cardLabel

    // El halo de la elegida: un borde azul tenue, 4 px por fuera.
    Rectangle {
        x: -root.ui.px(4)
        y: -root.ui.px(4)
        width: card.width + root.ui.px(8)
        height: card.height + root.ui.px(8)
        radius: root.ui.frame.cardRadius + root.ui.px(4)
        color: "transparent"
        border.width: 4
        border.color: Theme.frame.cardGlow
        visible: root.chosen
    }

    ClippingRectangle {
        id: card

        width: root.ui.frame.cardWidth
        height: root.ui.frame.cardHeight
        radius: root.ui.frame.cardRadius
        color: "#0b1122"

        scale: tap.pressed ? 0.97 : 1

        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Image {
            anchors.fill: parent
            source: root.source
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true

            // Solo lo que se ve, al doble de densidad: no el fondo entero de
            // 4K en memoria por cada tarjeta.
            sourceSize.width: root.ui.frame.cardWidth * 2
            sourceSize.height: root.ui.frame.cardHeight * 2
        }

        Item {
            id: overlay
            anchors.fill: parent
        }

        // El borde, encima de todo para que la imagen no lo tape.
        Rectangle {
            anchors.fill: parent
            radius: root.ui.frame.cardRadius
            color: "transparent"
            border.width: root.chosen || root.dropTarget ? 2 : 1
            border.color: root.dropTarget ? Theme.colors.accent
                        : root.chosen ? Theme.frame.cardChosen
                        : hover.hovered ? Qt.rgba(1, 1, 1, 0.34)
                        : Qt.rgba(1, 1, 1, 0.14)
        }

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: tap
            onTapped: root.clicked()
        }
    }

    // El nombre.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: card.height + root.ui.px(10)
        width: Math.min(root.ui.frame.cardWidth, name.implicitWidth + root.ui.px(24))
        height: root.ui.frame.cardLabel
        radius: height / 2
        color: root.chosen ? "#ffffff" : Qt.rgba(1, 1, 1, 0.10)

        Label {
            id: name

            anchors.fill: parent
            anchors.leftMargin: root.ui.px(12)
            anchors.rightMargin: root.ui.px(12)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.label
            color: root.chosen ? "#000000" : Theme.glass.content
            font.pixelSize: root.ui.text(12)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
}
