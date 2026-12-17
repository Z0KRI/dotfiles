// ÁTOMO: el filo de vidrio de un cajón que cuelga de arriba a la derecha.
//
// Dibuja un anillo redondeado tan grande que su lado de arriba y su lado
// derecho se salen del item: lo único que queda dentro es la orilla libre
// del cajón (el lado izquierdo, la esquina de abajo y el lado de abajo).
// Quien lo usa debe recortar (clip: true) para esconder el resto, que es
// donde el cajón se funde con el marco.
//
// El relleno es un degradado vertical: invisible arriba (donde el cajón aún
// es negro) y con todo su color en la orilla de abajo, como el bisel del
// liquid glass de iOS.

import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    // Grosor del anillo, en px.
    property real thickness: 1
    // Radio de la esquina de abajo a la izquierda.
    property real corner: 0
    property color color: "white"
    // Desde qué fracción de la altura empieza a verse (0 = arriba).
    property real from: 0.4

    // Cuánto se sale el anillo por arriba y por la derecha.
    readonly property real overflow: root.corner * 2 + root.thickness * 2

    preferredRendererType: Shape.CurveRenderer

    function roundedRect(x, y, w, h, r): string {
        r = Math.max(0, Math.min(r, w / 2, h / 2));
        const p = (px, py) => px + " " + py;
        return "M" + p(x + r, y)
            + " L" + p(x + w - r, y) + " Q" + p(x + w, y) + " " + p(x + w, y + r)
            + " L" + p(x + w, y + h - r) + " Q" + p(x + w, y + h) + " " + p(x + w - r, y + h)
            + " L" + p(x + r, y + h) + " Q" + p(x, y + h) + " " + p(x, y + h - r)
            + " L" + p(x, y + r) + " Q" + p(x, y) + " " + p(x + r, y) + " Z ";
    }

    ShapePath {
        strokeColor: "transparent"
        strokeWidth: 0
        // Dos rectángulos, uno dentro del otro: con OddEvenFill solo se
        // rellena la franja entre los dos.
        fillRule: ShapePath.OddEvenFill

        fillGradient: LinearGradient {
            x1: 0
            y1: 0
            x2: 0
            y2: root.height

            GradientStop { position: root.from; color: "transparent" }
            GradientStop { position: 1.0; color: root.color }
        }

        PathSvg {
            path: root.roundedRect(0, -root.overflow,
                                   root.width + root.overflow, root.height + root.overflow,
                                   root.corner)
                + root.roundedRect(root.thickness, -root.overflow,
                                   root.width + root.overflow, root.height + root.overflow - root.thickness,
                                   Math.max(0, root.corner - root.thickness))
        }
    }
}
