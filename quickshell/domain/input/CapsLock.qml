pragma Singleton

// DOMINIO: el indicador de Bloq Mayús de macOS Sonoma. Con Bloq Mayús
// activado y un campo de texto con el foco, una pastilla ⇪ va debajo del
// cursor de texto y lo sigue mientras escribes.
//
// Dónde va no lo decide nadie aquí: la pastilla es la ventana emergente de
// caps-caret (data/input) y la coloca Hyprland, pegada al cursor de texto.
// Este dominio decide cómo se ve (`style`) y se lo pasa. Si la app no dice
// dónde está su cursor (Code, Warp), no sale: nunca junto al puntero ni en
// otro lado.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland
import qs.data.input

Singleton {
    id: root

    readonly property bool engaged: CapsLockRepository.capsOn

    // La pastilla está debajo del cursor de texto ahora mismo.
    readonly property bool atCaret: root.engaged && CapsLockRepository.atCaret

    // ── Cómo se ve ──
    //
    // Los tokens de Theme.capsLock, a la escala del monitor enfocado (donde
    // está el campo de texto). Se le vuelve a pasar cuando cambia algo: el
    // color de acento se elige en Ajustes.
    readonly property Metrics ui: Theme.metricsFor(HyprlandRepository.focusedMonitorName)

    readonly property var style: ({
        width: root.ui.px(Theme.capsLock.width),
        height: root.ui.px(Theme.capsLock.height),
        icon: root.ui.px(Theme.capsLock.iconSize),
        below: root.ui.px(Theme.capsLock.below),
        color: Theme.colors.accent.toString(),
        glyph: Theme.capsLock.icon.codePointAt(0).toString(16),
        font: Theme.font.icon,
        open: Theme.capsLock.openDuration,
        close: Theme.capsLock.closeDuration,
        overshoot: Theme.capsLock.openOvershoot
    })

    onStyleChanged: CapsLockRepository.setStyle(root.style)
    Component.onCompleted: CapsLockRepository.setStyle(root.style)
}
