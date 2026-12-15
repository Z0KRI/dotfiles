// Aparece al tocar las teclas de brillo (F1 y F2 del teclado Mac) y se
// retira solo. Es el gemelo del volumen: mismo tamaño, misma barra
// (LevelPeek), otro ícono. El deslizador del Centro de control no lo llama:
// ahí ya ves el nivel.

import QtQuick
import qs.domain.island
import qs.core.theme
import qs.core.components.molecules
import qs.domain.desktop

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista, así que no puede leerlo de
    // una ventana (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    name: "brightness"
    priority: 60

    // De acompañante, en la pastilla de la derecha: el sol.
    compactGlyph: Theme.systemIcons.sun

    ephemeral: true
    timeout: 1800

    // El cuerpo más las dos alas: si cambian las alas (Theme.island), el
    // cuerpo se queda igual.
    contentWidth: root.ui.px(238) + root.ui.island.closedTopRadius * 2
    contentHeight: root.ui.island.closedHeight

    Connections {
        target: Brightness

        function onStepped() {
            root.poke();
        }
    }

    view: Component {
        LevelPeek {
            anchors.fill: parent
            glyph: Brightness.value < 0.5 ? Theme.systemIcons.sunDim : Theme.systemIcons.sun
            value: Brightness.value
            label: Brightness.percent + "%"
        }
    }
}