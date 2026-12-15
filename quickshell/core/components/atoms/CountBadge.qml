// ATOM: el circulito rojo con un número, como el de "1" junto a
// "Actualización de software disponible" en macOS. Con números de dos cifras
// se estira a píldora en vez de apretar el texto.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property int count: 0

    implicitHeight: root.ui.px(20)
    implicitWidth: Math.max(root.implicitHeight, number.implicitWidth + root.ui.px(12))
    radius: root.implicitHeight / 2
    color: "#ff3b30"

    Label {
        id: number

        anchors.centerIn: parent
        text: root.count > 99 ? "99+" : String(root.count)
        color: "white"
        font.pixelSize: root.ui.window.fontCaption
        font.weight: Font.DemiBold
    }
}
