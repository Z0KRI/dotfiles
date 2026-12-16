// ATOM: la batería en forma de aro, la de los AirPods.
//
// iOS no les pone la batería horizontal a los AirPods, les pone un anillo que
// se llena. Es su seña: un vistazo y sabes que eso es un audífono y no un
// teléfono. Por eso vive aparte de BatteryMeter en vez de ser un modo suyo.
//
// Dos trazos del mismo círculo: la pista tenue por debajo y, encima, el arco
// que se llena —del color del estado— desde arriba y en el sentido del reloj.
// El mismo renderizador de curvas que el notch, así que el borde sale limpio.
//
// Se mide con la LETRA a la que acompaña, como BatteryMeter y por lo mismo:
// en esta shell las cajas y el texto escalan distinto entre pantallas, y así
// el aro no se desacompasa del resto del aviso.

import QtQuick
import QtQuick.Shapes
import qs.core.theme

Item {
    id: root

    // De 0 a 1. Por debajo de 0 no hay dato y el aro queda vacío.
    property real level: 0

    property color tint: "white"
    property color track: Theme.island.track

    // La letra al que acompaña; de aquí salen el diámetro y el grosor.
    property int fontSize: 12

    property int size: Theme.ringSize(root.fontSize)
    property int thickness: Theme.ringThickness(root.fontSize)

    implicitWidth: root.size
    implicitHeight: root.size

    // Lo que se llena de verdad. Animado aparte del dato para que, cuando
    // LibrePods lea la batería un segundo después de conectar, el aro se vea
    // llenarse —como en el iPhone— en vez de aparecer lleno de golpe.
    property real _fill: Math.max(0, Math.min(1, root.level))

    Behavior on _fill {
        NumberAnimation {
            duration: 460
            easing.type: Easing.OutCubic
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // La pista: el círculo entero, apagado.
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.track
            strokeWidth: root.thickness
            capStyle: ShapePath.FlatCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: (root.width - root.thickness) / 2
                radiusY: (root.height - root.thickness) / 2
                startAngle: 0
                sweepAngle: 360
                moveToStart: true
            }
        }

        // El relleno: desde las doce (−90°) y en el sentido del reloj. Las
        // puntas redondas hacen que un 3 % se vea como un puntito y no como
        // una esquirla.
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.tint
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: (root.width - root.thickness) / 2
                radiusY: (root.height - root.thickness) / 2
                startAngle: -90
                sweepAngle: 360 * root._fill
                moveToStart: true
            }
        }
    }
}
