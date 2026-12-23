// ÁTOMO: un párrafo gris con enlaces en azul dentro ("… Más información…"),
// como los de Ajustes de macOS. El texto lleva <a href="algo">…</a>, y al
// hacer clic avisa con linkActivated("algo"): a dónde va lo decide quien lo usa.

import QtQuick
import qs.core.theme

Label {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    textFormat: Text.StyledText
    wrapMode: Text.WordWrap
    color: Theme.window.textMuted
    linkColor: Theme.colors.accent
    font.pixelSize: root.ui.window.fontCaption + 1

    // La manita solo encima del enlace, no de todo el párrafo.
    HoverHandler {
        cursorShape: root.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
