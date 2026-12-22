pragma Singleton

// DOMINIO: el indicador de Bloq Mayús de macOS Sonoma. Con Bloq Mayús
// activado y un campo de texto con el foco, una pastilla ⇪ va debajo del
// cursor de texto y lo sigue mientras escribes. Nunca junto al puntero ni
// en otro lado: si no se sabe dónde está el cursor, no sale.
//
// Hay dos formas de saber dónde está el cursor, y se usan en este orden:
//
//   1. caps-caret (método de entrada): Hyprland coloca la pastilla, pegada
//      al cursor de las apps que usan text-input (GTK, Qt, Zen, Ghostty).
//      En los popovers de GTK4 Hyprland la deja corrida justo lo que mide la
//      esquina del popover: caps-focus dice cuánto y se le pasa (`shift`).
//   2. caps-focus (accesibilidad): para las apps que por text-input no dicen
//      dónde está su cursor pero por accesibilidad sí (Code), y para los
//      navegadores (Zen), que por text-input cuentan dónde ESTABA el cursor
//      y por accesibilidad dónde está. Esa pastilla la dibuja modules/caps,
//      en la posición de la ventana más la del cursor dentro de ella.
//      En GTK y Qt no se usa aunque contesten: sus coordenadas por
//      accesibilidad vienen corridas unos píxeles (cuentan la sombra de la
//      ventana), y por text-input son exactas.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland
import qs.data.input

Singleton {
    id: root

    readonly property bool engaged: CapsLockRepository.capsOn

    // caps-caret ya la tiene debajo del cursor de texto.
    readonly property bool atCaret: root.engaged && CapsLockRepository.atCaret

    // El campo con el foco según accesibilidad, solo si es de la ventana que
    // tienes delante (el pid de las dos coincide).
    readonly property var field: {
        const field = CapsLockRepository.field;
        const window = root.window;
        return field && window && field.pid === window.pid ? field : null;
    }

    // La ventana activa ({ pid, x, y, width, height }). Se vuelve a leer
    // cuando cambia el campo: así, si cambias de ventana, cuenta la nueva.
    readonly property var window: {
        CapsLockRepository.field;
        return HyprlandRepository.activeWindow();
    }

    onEngagedChanged: {
        if (root.engaged)
            HyprlandRepository.refreshWindows();
        const window = HyprlandRepository.activeWindow();
        CapsLockRepository.watchFocus(root.engaged, window ? window.pid : 0);
    }

    // ── Popovers de GTK4: mover la pastilla de caps-caret ──

    readonly property point shift: root.field && root.field.popup
                                   ? Qt.point(root.field.popup.x, root.field.popup.y)
                                   : Qt.point(0, 0)

    onShiftChanged: CapsLockRepository.setShift(root.shift.x, root.shift.y)

    // ── La que dibuja modules/caps (Code, Zen) ──

    // Los toolkits cuyo cursor por accesibilidad es de fiar.
    readonly property var trusted: ["Gecko", "Chromium"]

    // Esta app dice bien su cursor por accesibilidad: manda esa pastilla y
    // caps-caret se calla.
    readonly property bool preferField: root.field !== null && root.field.caret !== null
                                        && root.trusted.includes(root.field.toolkit)

    onPreferFieldChanged: CapsLockRepository.setHidden(root.preferField)

    readonly property bool shown: root.engaged && root.field !== null && root.field.caret !== null
                                  && (root.preferField || !root.atCaret)

    // Su esquina de arriba a la izquierda, en el escritorio: debajo del
    // cursor, alineada a su izquierda.
    readonly property point anchor: {
        if (!root.shown)
            return Qt.point(0, 0);
        const caret = root.field.caret;
        return Qt.point(root.window.x + caret.x,
                        root.window.y + caret.y + caret.h + root.ui.px(Theme.capsLock.below));
    }

    // ── Cómo se ve ──
    //
    // Los tokens de Theme.capsLock, a la escala del monitor enfocado (donde
    // está el campo de texto). A caps-caret se le vuelve a pasar cuando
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
