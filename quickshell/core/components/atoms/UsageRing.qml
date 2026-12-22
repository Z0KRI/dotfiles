// ÁTOMO: un anillo de progreso. Una pista tenue completa y, encima, un arco
// del color que le pases que empieza arriba y avanza en el sentido del reloj.
// Lo de adentro (una letra, un ícono) lo pone quien lo usa, como hijo.
//
// Los nombres no chocan con los de Item (`color`, `radius`…): son FINAL.

import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property real value: 0             // 0–1
    property real stroke: 3.5
    property color tone: "white"
    property color track: Qt.rgba(1, 1, 1, 0.16)

    readonly property real arcRadius: Math.max(0, Math.min(root.width, root.height) / 2 - root.stroke / 2 - 0.5)

    // Animado: al cambiar el uso, el arco avanza en vez de saltar.
    property real shown: Math.max(0, Math.min(1, root.value))

    Behavior on shown {
        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.track
            strokeWidth: root.stroke
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: root.shown > 0.001 ? root.tone : "transparent"
            strokeWidth: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: -90
                sweepAngle: 360 * root.shown
            }
        }
    }
}
