// ÁTOMO: un ícono de fuente (un glifo).
//
// Dos formas de darle tamaño:
//   size  el tamaño de la FUENTE (font.pixelSize). Sirve para la fuente de
//         iconos SF (sf-symbols.ttf), que viene en tus dotfiles: mide igual en
//         todos lados.
//   ink   el tamaño del DIBUJO, en píxeles. Para glifos de Nerd Font, como el
//         logo de Arch: el mismo glifo mide 15, 21 o 25 px a pixelSize 25
//         según qué variante lo pinte (Mono, normal/Propo o Symbols Mono), y
//         cuál le toca depende de las fuentes instaladas en cada máquina. Con
//         `ink` se mide el glifo que de verdad se va a pintar y se ajusta la
//         fuente para que el dibujo mida eso, sea cual sea la variante.

import QtQuick
import qs.core.theme

Text {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property int size: root.ui.px(32)
    property int ink: 0

    text: root.icon
    color: Theme.colors.baseContent

    font.family: Theme.font.icon
    font.pixelSize: root.inkPixelSize > 0 ? root.inkPixelSize : root.size

    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    // Se mide a 100 px con la misma familia. tightBoundingRect sigue el glifo
    // que se usa en realidad, incluido el de una fuente de respaldo.
    FontMetrics {
        id: probe
        font.family: root.font.family
        font.pixelSize: 100   // solo para medir el glifo: no se escala
    }

    // Centrar el DIBUJO, no la celda. Un glifo de Nerd Font Mono se dibuja
    // desde una celda del ancho de una letra, y los anchos (los logos, casi
    // todos) se salen por la derecha: centrado por la celda, el logo queda
    // corrido hacia la derecha. Con `centerInk` se mide el dibujo que de
    // verdad se pinta (tightBoundingRect, con la fuente y el tamaño reales,
    // incluida la de respaldo) y se corre lo que haga falta para que su
    // centro caiga en el centro del ícono.
    //
    // Solo de lado. De alto, los glifos de Nerd Font ya vienen centrados en
    // la línea: medido, quedan a menos de un píxel del centro, y corregirlos
    // con las métricas de la línea los descentraba más.
    //
    // Es para un glifo solo dentro de un cuadro (un cuadrito, un círculo),
    // no para uno junto a texto.
    property bool centerInk: false

    FontMetrics {
        id: actual
        font: root.font
    }

    readonly property rect inkRect: root.centerInk && root.icon !== ""
        ? actual.tightBoundingRect(root.icon)
        : Qt.rect(0, 0, 0, 0)

    // El texto se centra por su avance; el dibujo empieza en inkRect.x desde
    // ahí.
    transform: Translate {
        x: root.inkRect.width > 0
            ? Math.round(actual.advanceWidth(root.icon) / 2 - (root.inkRect.x + root.inkRect.width / 2))
            : 0
    }

    readonly property real inkPixelSize: {
        if (root.ink <= 0 || root.icon === "")
            return 0;

        const height = probe.tightBoundingRect(root.icon).height;
        return height > 0 ? Math.round(root.ink * 100 / height) : 0;
    }
}
