// ATOM: tus AirPods Pro, con su SF Symbol (airpodspro).
//
// Antes era una silueta dibujada a mano, porque la fuente no traía AirPods.
// Desde que la fuente tiene todos los SF Symbols (fonts/sf-symbols.ttf), es
// el mismo glifo que en la barra, en Bluetooth, en Sonido y en Ajustes
// (Theme.systemIcons.airpodsPro). Se sigue llamando aparte porque la isla lo
// pone en un cuadro más grande que un glifo normal (el del giro del iPhone).
//
// El glifo es más ancho que alto (mide 1.16 de ancho por 0.76 de alto, en
// tamaños de fuente). A 0.68 del cuadro ocupa cuatro quintos de su ancho:
// a la altura del ícono del modo de la derecha, y a la par del giro.

import QtQuick
import qs.core.theme

Item {
    id: root

    property color color: Theme.island.fg

    Icon {
        anchors.fill: parent
        icon: Theme.systemIcons.airpodsPro
        size: Math.round(Math.min(root.width, root.height) * 0.68)
        color: root.color
        // Centrar el dibujo y no la celda: el glifo es ancho.
        centerInk: true
    }
}
