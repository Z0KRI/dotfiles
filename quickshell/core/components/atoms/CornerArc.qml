// ÁTOMO: el arco blanco que abraza la esquina redondeada de una ventana,
// como el de macOS Tahoe al acercar el cursor para redimensionar.
//
// El origen (0, 0) del átomo es la esquina de la caja de la ventana; el
// arco va por FUERA de su curva, separado `gap`, y sigue un poco por cada
// orilla (`reach`). Se dibuja para la esquina de arriba a la izquierda y se
// refleja para las otras (right / bottom).
//
//            ╭────     ← sigue `reach` por la orilla de arriba
//            │
//            │         ← y por la de la izquierda
//
// `progress` (0 → 1) lo hace crecer desde la curva hacia las orillas.

import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property bool right: false
    property bool bottom: false

    property real radius: 10       // el redondeo de la ventana
    property real gap: 4
    property real reach: 18
    property real progress: 1
    property real stroke: 4
    property color color: "white"

    readonly property real big: root.radius + root.gap
    readonly property real along: root.reach * root.progress

    width: 1
    height: 1
    preferredRendererType: Shape.CurveRenderer

    transform: Scale {
        xScale: root.right ? -1 : 1
        yScale: root.bottom ? -1 : 1
    }

    ShapePath {
        strokeColor: root.color
        strokeWidth: root.stroke
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        // Baja por la orilla izquierda, da la vuelta a la esquina (en el
        // sentido del reloj) y sigue por la de arriba.
        startX: -root.gap
        startY: root.radius + root.along

        PathLine {
            x: -root.gap
            y: root.radius
        }

        PathArc {
            x: root.radius
            y: -root.gap
            radiusX: root.big
            radiusY: root.big
        }

        PathLine {
            x: root.radius + root.along
            y: -root.gap
        }
    }
}
