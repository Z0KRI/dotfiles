// Aparece cuando cambia el volumen y se retira solo. Es el "sneak peek" de
// Boring Notch: el notch cerrado se ensancha, sin cambiar de alto. El brillo
// es su gemelo: los dos usan LevelPeek.

import QtQuick
import qs.domain.island
import qs.core.theme
import qs.core.components.molecules
import qs.domain.audio

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "volume"
    priority: 60

    // De acompañante, en la pastilla de la derecha: el altavoz, con el nivel que toque.
    compactGlyph: Theme.systemIcons.volume[Audio.level]

    ephemeral: true
    timeout: 1800

    // El cuerpo más las dos alas: si cambian las alas (Theme.island), el
    // cuerpo se queda igual.
    contentWidth: root.ui.px(238) + root.ui.island.closedTopRadius * 2
    contentHeight: root.ui.island.closedHeight

    // No reaccionar al primer valor que publica Pipewire al arrancar.
    property bool armed: false

    Timer {
        interval: 800
        running: true
        onTriggered: root.armed = true
    }

    Connections {
        target: Audio

        function onChanged() {
            if (root.armed)
                root.poke();
        }
    }

    view: Component {
        LevelPeek {
            anchors.fill: parent
            glyph: Theme.systemIcons.volume[Audio.level]
            value: Audio.muted ? 0 : Audio.percent / 100
            label: Audio.label
        }
    }
}