// La feature del impulso al interactuar, del lado del teclado y de la
// terminal. Qué es y sus reglas: domain/power/Boost.
//
// ⌘ (SUPER) al presionarse llega aquí directo de Hyprland (hl.dsp.global en
// hypr/theme/config/keybindings.lua), antes de que pulses la segunda tecla:
// esos ~100 ms de ventaja son los que dejan al procesador despierto para
// cuando llega el atajo de verdad (⌘ Espacio, ⌘ ⇧ V, ⌘ ,…).
//
//   qs ipc call boost dump     el estado y las cuentas, en JSON
//   qs ipc call boost off      apagarlo sin pasar por Ajustes (Ajustes se
//   qs ipc call boost on       abre con una de las cosas que el impulso mira)
//   qs ipc call boost retry    volver a arrancar el ayudante si se rindió
//
// No dibuja nada: es solo la puerta. Por eso es un Scope y no una ventana.

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.domain.power

Scope {
    GlobalShortcut {
        name: "warmup"
        description: "Aviso de que viene un atajo (impulso al interactuar)"
        onPressed: Boost.request("warm")
    }

    IpcHandler {
        target: "boost"

        function dump(): string {
            return JSON.stringify(Boost.dump(), null, 2);
        }

        function on(): void {
            Boost.setEnabled(true);
        }

        function off(): void {
            Boost.setEnabled(false);
        }

        function retry(): void {
            Boost.retry();
        }
    }
}
