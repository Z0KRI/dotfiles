pragma Singleton

// DOMINIO: la autocorrección, como la de macOS: al escribir mal una palabra
// sale debajo del cursor la buena, y al poner el espacio se cambia. Con
// Retroceso (justo después) se ofrece volver a la tuya, y con otro vuelve y ya
// no se corrige; la × de la burbuja hace lo mismo sin llegar a cambiarla.
//
// Quien ve lo que escribes y decide la corrección es data/input/caps-caret.c
// con autocorrect.c. Aquí se decide:
//   - Si está encendida (Ajustes › Teclado).
//   - Dónde no: en las apps de `code` (en un programa, casi nada es una
//     palabra del diccionario) y en las que no hicieron bien un cambio.
//     Contraseñas, correos y direcciones web los descarta caps-caret, que es
//     a quien la app le dice qué clase de campo es.
//   - Qué palabras aprendió: se guardan en tus preferencias.
//   - Cómo se ve la burbuja (Theme.autocorrect, a la escala del monitor).

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland
import qs.data.input
import qs.data.system

Singleton {
    id: root

    // Hay con qué corregir (hunspell y el diccionario de español).
    readonly property bool available: CapsLockRepository.spelling

    readonly property bool enabled: PreferencesRepository.autocorrect

    function setEnabled(on: bool): void {
        PreferencesRepository.autocorrect = on;
    }

    // ── Dónde no ──

    readonly property var code: [
        /^((code|code-oss|code-insiders|codium|vscodium|cursor|windsurf)(-url-handler)?|zed|dev\.zed\.zed(-preview)?|kate|neovide|emacs)$/i,
        // Los mismos editores instalados con Flatpak: su clase es el id de la app.
        /^(com\.visualstudio\.code(-oss|\.insiders)?|com\.vscodium\.codium(-insiders)?|com\.cursor\.cursor)$/i,
        /^jetbrains-/i,
        /^(com\.mitchellh\.ghostty|dev\.warp\.warp|warp-terminal|kitty|alacritty|foot|footclient|org\.kde\.konsole|org\.wezfurlong\.wezterm)$/i
    ]

    // { clase: cuántas veces no hizo bien el cambio }. A la segunda se la
    // deja en paz hasta reiniciar la shell: una sola puede ser mala suerte
    // (tecleaste justo a la mitad).
    property var failures: ({})

    readonly property string app: HyprlandRepository.activeAppId

    readonly property bool welcome: !root.code.some(pattern => pattern.test(root.app))
                                    && (root.failures[root.app] ?? 0) < 2

    onEnabledChanged: CapsLockRepository.setCorrecting(root.enabled)
    onWelcomeChanged: CapsLockRepository.setPaused(!root.welcome)

    // ── Las aprendidas ──

    readonly property var learned: PreferencesRepository.autocorrectLearned

    function forgetLearned(): void {
        PreferencesRepository.autocorrectLearned = [];
    }

    onLearnedChanged: CapsLockRepository.setLearned(root.learned)

    Connections {
        target: CapsLockRepository

        function onLearnedWord(word: string): void {
            const key = word.toLowerCase();
            if (!root.learned.includes(key))
                PreferencesRepository.autocorrectLearned = root.learned.concat([key]);
        }

        function onChangeFailed(): void {
            const next = Object.assign({}, root.failures);
            next[root.app] = (next[root.app] ?? 0) + 1;
            root.failures = next;
            if (next[root.app] === 2)
                console.warn("autocorrección: «" + root.app + "» no hace bien los cambios; ahí no se corrige");
        }
    }

    // ── Cómo se ve ──

    readonly property Metrics ui: Theme.metricsFor(HyprlandRepository.focusedMonitorName)

    readonly property var bubble: ({
        "bubble-height": root.ui.px(Theme.autocorrect.height),
        "bubble-text": root.ui.px(Theme.autocorrect.fontSize),
        "bubble-font": Theme.font.ui,
        "bubble-bg": Theme.autocorrect.background.toString(),
        "bubble-border": Theme.autocorrect.border.toString(),
        "bubble-ink": Theme.colors.accent.toString(),
        "bubble-close": Theme.autocorrect.close.toString()
    })

    onBubbleChanged: CapsLockRepository.setBubble(root.bubble)

    Component.onCompleted: {
        CapsLockRepository.setBubble(root.bubble);
        CapsLockRepository.setLearned(root.learned);
        CapsLockRepository.setPaused(!root.welcome);
        CapsLockRepository.setCorrecting(root.enabled);
    }
}
