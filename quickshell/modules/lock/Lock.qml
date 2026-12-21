// La feature de la pantalla de bloqueo: tu shell es el bloqueador de la
// sesión (en lugar de hyprlock).
//
// Usa el protocolo de Wayland ext-session-lock (WlSessionLock): el mismo de
// hyprlock. Lo que lo hace seguro es que el bloqueo lo sostiene Hyprland,
// no la shell: si la shell se cae con la pantalla bloqueada, Hyprland deja
// los monitores tapados de un color y no enseña nada. Al volver la shell, se
// vuelve a bloquear sola (ver data/session/LockRepository: la marca) y entras
// con tu contraseña.
//
// Por IPC, para el atajo de Hyprland (y más adelante hypridle):
//   qs ipc call lock lock      bloquea
//   qs ipc call lock status    "locked" o "unlocked"
//
// A propósito NO hay "unlock" por IPC: cualquier programa tuyo podría
// llamarlo. Solo se desbloquea con la contraseña.
//
// Para probar el diseño sin bloquear nada:
//   qs -p ~/.config/quickshell/lock-preview.qml

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.domain.session

Scope {
    id: root

    IpcHandler {
        target: "lock"

        function lock(): void {
            LockScreen.lock();
        }
        function status(): string {
            return LockScreen.locked ? "locked" : "unlocked";
        }
    }

    WlSessionLock {
        id: session

        locked: LockScreen.locked

        // Uno por monitor.
        LockSurface {}
    }

    // ¿La shell anterior se fue con la pantalla bloqueada?
    Component.onCompleted: LockScreen.restore()
}
