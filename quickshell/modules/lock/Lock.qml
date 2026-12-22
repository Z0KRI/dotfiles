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
// También se bloquea sola antes de dormirse (cerrar la tapa, Suspender) y
// con `loginctl lock-session`: ver data/session/SleepRepository.
//
// Por IPC, para el atajo de Hyprland:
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

        // Hyprland confirma que ya tapó todo: con eso la laptop puede dormir
        // (LockScreen.letSleep).
        onSecureChanged: LockScreen.secure = session.secure

        // Uno por monitor.
        LockSurface {}
    }

    Component.onCompleted: {
        // ¿La shell anterior se fue con la pantalla bloqueada?
        LockScreen.restore();
        // Bloquear antes de dormir (la tapa de la laptop) y con
        // `loginctl lock-session`.
        LockScreen.watchSleep();
    }
}
