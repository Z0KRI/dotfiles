// ATOM: una tecla dibujada, de las que salen en la chuleta de atajos.
//
// No es un botón: no se pulsa, no responde al ratón y no tiene estados. Es
// tipografía con una caja alrededor, y por eso mide lo que mide su texto en
// vez de pedir un ancho fijo — "SUPER" y "V" no pueden ocupar lo mismo o la
// fila parece una tabla mal cuadrada.
//
// No importa Metrics: el tamaño entra desde fuera, como en IslandShape. Un
// atom que no sabe de pantallas se puede usar en cualquiera.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    property string text: ""
    property int fontSize: 11
    property int padding: 7
    property color contentColor: Theme.glass.content

    implicitWidth: label.implicitWidth + root.padding * 2
    implicitHeight: Math.round(root.fontSize * 2)

    radius: Math.round(root.height * 0.32)
    color: Qt.rgba(1, 1, 1, 0.1)

    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.07)

    Label {
        id: label

        anchors.centerIn: parent

        text: root.text
        color: root.contentColor
        font.pixelSize: root.fontSize

        // Las teclas se leen de un vistazo, no se leen de corrido: con un
        // poco de aire entre letras "SUPER" deja de parecer una palabra.
        font.letterSpacing: 0.4
        font.weight: Font.Medium
    }
}
