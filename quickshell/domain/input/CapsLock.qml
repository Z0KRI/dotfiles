pragma Singleton

// DOMINIO: el indicador de Bloq Mayús de macOS Sonoma. Decide si se ve,
// dónde y cómo.
//
//   - Con Bloq Mayús activado y un campo de texto con el foco, va debajo del
//     cursor de texto y lo sigue mientras escribes, como en macOS. Esa
//     pastilla la pone Hyprland en su sitio y la dibuja caps-caret
//     (data/input): este dominio solo le dice cómo se ve (`style`).
//   - Si la app no dice dónde está su cursor (Code, Warp…), la dibuja
//     modules/caps junto al puntero al activar Bloq Mayús, y se va a los
//     2,5 s: el puntero no se puede seguir sin estar preguntándole a Hyprland
//     a cada rato.
//
// Las coordenadas del puntero son las del escritorio (las de Hyprland): cada
// monitor resta su posición.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland
import qs.data.input

Singleton {
    id: root

    readonly property bool engaged: CapsLockRepository.capsOn

    // La pastilla ya está debajo del cursor de texto.
    readonly property bool atCaret: root.engaged && CapsLockRepository.atCaret

    // Recién activado y sin cursor de texto: junto al puntero un momento.
    property bool pointerMoment: false

    // La de junto al puntero (la que dibuja modules/caps).
    readonly property bool shown: root.engaged && !root.atCaret
                                  && root.pointerMoment && CapsLockRepository.pointer !== null

    // Dónde va su esquina de arriba a la izquierda.
    readonly property point anchor: {
        const p = CapsLockRepository.pointer;
        if (p)
            return Qt.point(p.x + Theme.capsLock.pointerOffsetX, p.y + Theme.capsLock.pointerOffsetY);
        return Qt.point(0, 0);
    }

    onEngagedChanged: {
        pointerTimer.stop();
        root.pointerMoment = false;
        // Al activarlo, darle un momento a caps-caret para encontrar el
        // cursor de texto; si no, la pastilla saldría un instante junto al
        // puntero en TODAS las apps.
        if (root.engaged)
            caretWait.restart();
        else
            caretWait.stop();
    }

    Timer {
        id: caretWait

        interval: Theme.capsLock.caretWait
        onTriggered: {
            if (root.atCaret)
                return;
            CapsLockRepository.askPointer();
            root.pointerMoment = true;
            pointerTimer.restart();
        }
    }

    Timer {
        id: pointerTimer

        interval: Theme.capsLock.pointerDuration
        onTriggered: root.pointerMoment = false
    }

    // ── Cómo se ve la de debajo del cursor de texto ──
    //
    // Los mismos tokens que la de modules/caps, a la escala del monitor
    // enfocado (donde está el campo de texto). Se le vuelve a pasar cuando
    // cambia algo: el color de acento se elige en Ajustes.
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
