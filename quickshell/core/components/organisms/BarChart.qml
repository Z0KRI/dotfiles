pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// ORGANISMO: una gráfica de barras como las de Batería en macOS: título,
// barras de izquierda a derecha, rejilla, valores del eje a la DERECHA y
// horas (y fechas) abajo.
//
// No sabe de baterías: recibe las barras ya en 0–1 y dónde va cada marca.
//   bars:   [{ value: 0–1 (o -1: sin dato, no se dibuja), accent: bool }]
//           `accent` pinta una franja bajo la barra (en Batería: cargando).
//   yMarks: [{ at: 0–1, text: "50 %" }]   líneas horizontales
//   xMarks: [{ at: 0–1, text: "15", sub: "16 dic" }]   líneas verticales

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string title: ""
    property var bars: []
    property var yMarks: []
    property var xMarks: []
    property color color: Theme.colors.success
    property color accentColor: Theme.colors.success
    property real plotHeight: root.ui.px(86)

    readonly property bool hasSubs: root.xMarks.some(m => (m.sub ?? "") !== "")

    readonly property real axisWidth: root.ui.px(46)
    readonly property real plotWidth: Math.max(1, root.width - root.axisWidth)
    readonly property real step: root.plotWidth / Math.max(1, root.bars.length)

    width: parent ? parent.width : implicitWidth
    implicitHeight: heading.height + root.ui.px(6) + root.plotHeight + root.ui.px(6)
                    + root.ui.px(16) + (root.hasSubs ? root.ui.px(14) : 0)

    Label {
        id: heading

        width: parent.width
        text: root.title
        color: Theme.window.text
        font.pixelSize: root.ui.window.fontBody
        font.weight: Font.DemiBold
    }

    Item {
        id: plot

        y: heading.height + root.ui.px(6)
        width: root.plotWidth
        height: root.plotHeight

        // Rejilla: horizontales en cada marca del eje y verticales en cada hora.
        Repeater {
            model: root.yMarks

            Rectangle {
                id: hLine

                required property var modelData

                x: 0
                y: Math.round((1 - hLine.modelData.at) * (plot.height - 1))
                width: root.width
                height: 1
                color: Theme.window.separator
            }
        }

        Repeater {
            model: root.xMarks

            Rectangle {
                id: vLine

                required property var modelData

                x: Math.round(vLine.modelData.at * plot.width)
                y: 0
                width: 1
                height: plot.height + root.ui.px(4)
                color: Theme.window.separator
            }
        }

        Repeater {
            model: root.bars.length

            Item {
                id: bar

                required property int index
                readonly property var entry: root.bars[bar.index] ?? { value: -1 }
                readonly property real value: typeof bar.entry === "number" ? bar.entry : (bar.entry.value ?? -1)

                x: bar.index * root.step
                width: root.step
                height: plot.height

                Rectangle {
                    visible: bar.value >= 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: Math.max(1, Math.round(root.step * 0.72))
                    // Hasta un dato de 0 deja ver una rayita: hubo medición.
                    height: Math.max(1, Math.round(bar.value * plot.height))
                    radius: Math.min(width / 2, root.ui.px(2))
                    color: root.color
                }

                Rectangle {
                    visible: bar.entry.accent === true
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: -root.ui.px(5)
                    width: parent.width + 1
                    height: root.ui.px(3)
                    color: root.accentColor
                }
            }
        }
    }

    // Valores del eje, a la derecha.
    Repeater {
        model: root.yMarks

        Label {
            id: yLabel

            required property var modelData

            x: root.plotWidth + root.ui.px(8)
            y: plot.y + (1 - yLabel.modelData.at) * (plot.height - 1) - height / 2
            text: yLabel.modelData.text
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption
        }
    }

    // Horas y fechas, abajo, empezando en su línea.
    Repeater {
        model: root.xMarks

        Column {
            id: xLabel

            required property var modelData

            x: Math.round(xLabel.modelData.at * root.plotWidth) + root.ui.px(3)
            y: plot.y + plot.height + root.ui.px(6)

            Label {
                text: xLabel.modelData.text ?? ""
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
            }

            Label {
                text: xLabel.modelData.sub ?? ""
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
            }
        }
    }
}
