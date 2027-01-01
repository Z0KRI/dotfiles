// ÁTOMO: barras de audio, como las de la Dynamic Island cuando suena algo.
//
// Solo dibuja. Con `levels` (una lista de 0 a 1, una por barra) cada barra
// mide lo que le toca: son las de verdad, del espectro del audio. Sin
// `levels` (no hay cava), un adorno: suben y bajan desfasadas, como antes.
// En pausa (`playing` en falso), todas quietas en su alto mínimo: puntos.
//
// Centradas en vertical, como en el iPhone: crecen hacia arriba y hacia
// abajo a la vez.

import QtQuick

Row {
    id: root

    property int count: 6
    property var levels: []
    property bool playing: false
    property color color: "white"

    property real barWidth: 3
    property real minHeight: 3
    property real maxHeight: 16

    // Los datos de verdad llegan a 30 cuadros por segundo; entre uno y otro
    // la barra se desliza este tiempo, para que no salte. 0 = sin deslizar
    // (un paso por dato): deslizando siempre hay una animación en marcha, y
    // la ventana se pinta a la frecuencia del monitor.
    property int smoothing: 45

    readonly property bool live: root.levels && root.levels.length > 0

    Repeater {
        model: root.count

        Item {
            id: slot

            required property int index

            width: root.barWidth
            height: root.maxHeight

            // El adorno (sin datos): sube y baja, cada una con su retraso.
            property real fake: 0

            SequentialAnimation on fake {
                running: root.playing && !root.live
                loops: Animation.Infinite

                PauseAnimation {
                    duration: slot.index * 90
                }

                NumberAnimation {
                    to: 1
                    duration: 330
                    easing.type: Easing.InOutSine
                }

                NumberAnimation {
                    to: 0
                    duration: 330
                    easing.type: Easing.InOutSine
                }
            }

            readonly property real level: !root.playing ? 0
                : root.live ? (root.levels[slot.index] ?? 0)
                : slot.fake

            Rectangle {
                anchors.centerIn: parent

                width: parent.width
                radius: width / 2
                color: root.color

                height: root.minHeight + (root.maxHeight - root.minHeight) * slot.level

                Behavior on height {
                    enabled: root.live && root.smoothing > 0
                    NumberAnimation {
                        duration: root.smoothing
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: 400
                    }
                }
            }
        }
    }
}
