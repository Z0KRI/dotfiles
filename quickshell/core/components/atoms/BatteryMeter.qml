// ATOM: una batería dibujada, la del aviso de la isla.
//
// Dibujada y no un glifo de fuente, y esa es toda la razón de que exista: un
// glifo tiene tres o cuatro niveles y salta de uno a otro; esta se llena de
// verdad, proporcional al porcentaje, y es lo que hace que un 78 % y un 62 %
// se vean distintos como en el iPhone.
//
// Tres piezas: el cuerpo, lo que lleva dentro y el tope de la punta. El
// cuerpo NO es un contorno: es el mismo color del relleno, muy transparente.
// Así la parte vacía se tiñe sola del color que toque y los dos tonos salen
// siempre a juego, sin una segunda variable de color que mantener.
//
// `inverted` es para cuando va dentro de la cápsula de color del aviso: ahí
// el cuerpo es oscuro y lo que se llena es del color de la cápsula, justo al
// revés. Es lo que hace iOS con el modo de ahorro.
//
// Y no se mide en píxeles sino con la LETRA a la que acompaña. En esta shell
// las cajas y el texto escalan con factores distintos entre breakpoints, así
// que una batería en píxeles fijos y el porcentaje de al lado se van
// separando de una pantalla a otra. Con `fontSize` crecen juntos siempre —
// que es también cómo se comporta en iOS, donde es un símbolo de la fuente.

import QtQuick
import qs.core.theme

Item {
    id: root

    // De 0 a 1. Por debajo de 0 no hay dato y se dibuja vacía.
    property real level: 0

    property color tint: "white"

    // El fondo sobre el que va, para el modo invertido.
    property color surface: "black"

    property bool inverted: false

    // El tamaño de letra al que acompaña. De aquí sale todo lo demás.
    property int fontSize: 13

    // El cuerpo y el tope de la punta. Normalmente no se tocan: salen de la
    // letra. Se dejan abiertos por si algún día hace falta una batería que no
    // acompañe a ningún texto.
    property int bodyWidth: Theme.meterBody(root.fontSize)
    property int bodyHeight: Theme.meterTall(root.fontSize)
    property int nub: Theme.meterNub(root.fontSize)

    implicitWidth: root.bodyWidth + root.nub + Math.round(root.nub / 2)
    implicitHeight: root.bodyHeight

    Rectangle {
        id: body

        width: root.bodyWidth
        height: root.bodyHeight
        anchors.verticalCenter: parent.verticalCenter

        radius: Math.round(height * 0.32)

        // Invertida, el cuerpo es el hueco oscuro dentro de la cápsula.
        color: root.inverted ? root.surface : Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.3)

        // Lo que queda de carga, PROPORCIONAL al nivel en todo el rango.
        //
        // Antes tenía un ancho mínimo igual a su alto (para que un 1 % se
        // viera), pero en una barra chica ese mínimo equivalía a casi el 40 %:
        // de 0 a 39 % la batería se veía igual. Ahora el mínimo es de 2 px y
        // el redondeo se achica con el ancho (nunca más de la mitad), así que
        // un 5 % es una rayita a la izquierda —como en iOS— y un 30 % se ve
        // distinto de un 15 %.
        Rectangle {
            x: inset
            y: inset
            height: parent.height - inset * 2
            radius: Math.min(Math.round(height * 0.3), width / 2)

            readonly property int inset: Math.max(1, Math.round(parent.height * 0.14))

            width: root.level <= 0
                ? 0
                : Math.max(2, Math.round((parent.width - inset * 2) * Math.min(1, root.level)))

            color: root.tint

            Behavior on width {
                NumberAnimation {
                    duration: 320
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    // El tope de la punta, del color del cuerpo: es parte de la carcasa, no
    // de la carga.
    Rectangle {
        anchors.left: body.right
        anchors.leftMargin: Math.round(root.nub / 2)
        anchors.verticalCenter: parent.verticalCenter

        width: root.nub
        height: Math.round(root.bodyHeight * 0.38)
        radius: Math.round(width / 2)

        color: body.color
    }
}
