// ATOM: la silueta de unos AirPods Pro, dibujada.
//
// Los demás aparatos de la isla salen con un glifo de Lucide, pero Lucide no
// trae AirPods —evita los iconos de marca—, y un glifo de Nerd Font dependería
// de qué fuentes tengas instaladas. Así que esto es un trazado propio: se tiñe
// con el color que se le pase y escala sin pixelarse, como el notch.
//
// Un solo pod dibujado (el derecho) y su espejo para el izquierdo, con un
// Scale alrededor del centro del lienzo de 24. Así hay una sola forma que
// mantener, no dos que se tienen que parecer.

import QtQuick
import QtQuick.Shapes
import qs.core.theme

Item {
    id: root

    property color color: Theme.island.fg

    // El lienzo de diseño es 24×24; todo se escala a lo que mida el item.
    readonly property real _unit: Math.min(root.width, root.height) / 24

    // El pod derecho: el bulbo (una elipse inclinada) y el tallo (una cápsula
    // corta). En coordenadas del lienzo de 24.
    readonly property string _bulb: "M 20.14 7.75 A 3.60 4.20 22 0 1 13.46 5.05 A 3.60 4.20 22 0 1 20.14 7.75 Z"
    readonly property string _stem: "M 16.65 8.40 H 16.65 A 1.45 1.45 0 0 1 18.10 9.85 V 14.35 A 1.45 1.45 0 0 1 16.65 15.80 H 16.65 A 1.45 1.45 0 0 1 15.20 14.35 V 9.85 A 1.45 1.45 0 0 1 16.65 8.40 Z"

    // El lienzo, centrado y escalado. Dibujar en 24 y escalar el conjunto deja
    // el trazado en números redondos y el pod derecho y el izquierdo
    // exactamente simétricos.
    Item {
        anchors.centerIn: parent

        width: 24
        height: 24
        scale: root._unit

        // El pod derecho.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.color
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: root._bulb }
            }

            ShapePath {
                fillColor: root.color
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: root._stem }
            }
        }

        // El izquierdo: el mismo, espejado sobre el centro del lienzo.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            transform: Scale {
                xScale: -1
                origin.x: 12
            }

            ShapePath {
                fillColor: root.color
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: root._bulb }
            }

            ShapePath {
                fillColor: root.color
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: root._stem }
            }
        }
    }
}
