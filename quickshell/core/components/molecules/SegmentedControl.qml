// MOLÉCULA: control segmentado de macOS: una cápsula con opciones y la
// elegida resaltada. El resaltado se desliza con tu rebote al cambiar.
//
// `options` es una lista de { value, label }. Cada segmento mide lo que su
// texto más un margen. Para saber cuánto mide un texto sin crear un Label
// por cada uno se usa FontMetrics.advanceWidth(); con eso salen los anchos y
// dónde empieza cada segmento, y el resaltado solo tiene que ir ahí.
//
// Con `stretch`, los segmentos se reparten el ancho que le des, a partes
// iguales (el "Últimas 24 horas | Últimos 10 días" de Batería).

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property var options: []
    property var current
    property bool stretch: false

    signal selected(var value)

    readonly property int currentIndex: root.options.findIndex(option => option.value === root.current)

    // Lo que mide cada uno por su texto. De aquí sale implicitWidth, que así
    // no depende del ancho (si dependiera, con `stretch` se perseguirían).
    readonly property var naturalWidths: root.options.map(option =>
        Math.ceil(metrics.advanceWidth(option.label)) + 24)

    readonly property var widths: root.stretch
        ? root.options.map(() => (root.width - root.ui.px(4)) / Math.max(1, root.options.length))
        : root.naturalWidths

    // offsets[i] = dónde empieza el segmento i.
    readonly property var offsets: root.widths.reduce((list, width) =>
        list.concat([list[list.length - 1] + width]), [0])

    implicitWidth: root.naturalWidths.reduce((sum, width) => sum + width, 0) + root.ui.px(4)
    implicitHeight: root.ui.px(26)
    radius: root.ui.px(7)
    color: Theme.window.control

    FontMetrics {
        id: metrics
        font.family: Theme.font.ui
        font.pixelSize: root.ui.window.fontBody - 1
        font.weight: Font.Medium
    }

    Rectangle {
        visible: root.currentIndex >= 0
        x: root.ui.px(2) + (root.offsets[root.currentIndex] ?? 0)
        y: root.ui.px(2)
        width: root.widths[root.currentIndex] ?? 0
        height: root.height - root.ui.px(4)
        radius: root.ui.px(5)
        color: Theme.window.controlRaised
        border.width: 1
        border.color: Theme.window.controlBorder

        Behavior on x {
            NumberAnimation {
                duration: Theme.motion.duration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.motion.spring
            }
        }

        Behavior on width {
            NumberAnimation { duration: Theme.motion.duration; easing.type: Easing.OutCubic }
        }
    }

    Row {
        x: root.ui.px(2)
        y: root.ui.px(2)

        Repeater {
            model: root.options

            Item {
                id: segment

                required property var modelData
                required property int index

                width: root.widths[segment.index] ?? 0
                height: root.height - root.ui.px(4)

                Label {
                    anchors.centerIn: parent
                    text: segment.modelData.label
                    color: Theme.window.text
                    font.pixelSize: root.ui.window.fontBody - 1
                    font.weight: segment.index === root.currentIndex ? Font.Medium : Font.Normal
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.selected(segment.modelData.value)
                }
            }
        }
    }
}
