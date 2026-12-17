// ÁTOMO: un SF Symbol (el ícono de Apple) teñido del color que se le pida.
//
// Los SF Symbols NO se pueden usar como fuente en Linux: la SF Pro que Apple
// deja descargar trae solo la tipografía de texto, no los símbolos (esos viven
// en la app SF Symbols, solo de macOS). Así que van como imagen, en assets/sf/.
// Son PNG y no SVG porque el motor SVG de Qt dibuja mal algunos (switch.2 salía
// deforme); rasterizados a PNG blanco con fondo transparente se ven perfectos.
//
// Son dibujos de una sola tinta. Aquí NO se usa su color: se toma solo su FORMA
// como recorte (máscara) y se rellena con el color del tema. Por eso sirve de
// cualquier color —normal, activo, rojo de alerta— sin tocar el archivo. El
// tinte es con MultiEffect, el mismo que ya usa CoverArt.
//
// Se mide por `size` (el lado del cuadro). El símbolo entra centrado y a
// proporción, como un glifo.

import QtQuick
import QtQuick.Effects
import qs.core.theme

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property url source
    property color color: Theme.colors.baseContent
    property int size: root.ui.px(18)

    implicitWidth: root.size
    implicitHeight: root.size

    // El glifo, SOLO para medir su forma: es la máscara, no se pinta. Se
    // rasteriza al doble del tamaño para que quede nítido en pantallas densas.
    Image {
        id: shape
        anchors.fill: parent
        source: root.source
        sourceSize.width: root.size * 2
        sourceSize.height: root.size * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: false
    }

    // El color plano, recortado con la forma del glifo.
    Rectangle {
        id: fill
        anchors.fill: parent
        color: root.color
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: fill
        maskEnabled: true
        maskSource: shape
    }
}
