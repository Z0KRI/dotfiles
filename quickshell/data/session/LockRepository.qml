pragma Singleton

// REPOSITORIO: la pantalla de bloqueo por dentro.
//
// Dos cosas del sistema viven aquí:
//
// 1. PAM (Quickshell.Services.Pam). Revisa la contraseña con el archivo
//    pam/lockscreen de esta carpeta. El flujo es el del ejemplo oficial de
//    Quickshell: al mandar la contraseña se abre una sesión de PAM; PAM pide
//    "Password:" (responseRequired) y se le responde con lo que escribiste;
//    al terminar avisa con completed(resultado).
//
// 2. La MARCA de "estoy bloqueada": un archivo vacío en $XDG_RUNTIME_DIR
//    (se borra solo al cerrar sesión o apagar). Sirve para una cosa: si la
//    shell se reinicia o se cae con la pantalla bloqueada, Hyprland deja la
//    pantalla tapada de un color (nunca expone tu sesión), y la shell nueva,
//    al ver la marca, vuelve a bloquear para que puedas entrar. Para que
//    Hyprland deje a la shell nueva tomar el bloqueo hace falta
//    misc.allow_session_lock_restore (hypr/theme/config/look_feel.lua).
//
// El bloqueo en sí (las ventanas que tapan cada monitor) es de
// modules/lock: aquí solo está el estado.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

Singleton {
    id: root

    property bool locked: false

    // PAM está revisando (desde que mandas hasta que responde).
    readonly property bool checking: pam.active

    readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/z0-shell-locked"

    signal succeeded()
    signal failed()
    signal errored(string message)

    function lock(): void {
        root.locked = true;
        Quickshell.execDetached(["touch", root.marker]);
    }

    function unlock(): void {
        if (pam.active)
            pam.abort();
        root.locked = false;
        Quickshell.execDetached(["rm", "-f", root.marker]);
    }

    // Revisa `password` con PAM. La respuesta llega por succeeded / failed /
    // errored.
    function authenticate(password: string): void {
        if (pam.active || password === "")
            return;
        root.pending = password;
        if (!pam.start()) {
            root.pending = "";
            root.errored("No se pudo revisar la contraseña (PAM no arrancó).");
        }
    }

    // ¿Se quedó la marca de una shell anterior? Entonces se bloquea.
    function restore(): void {
        probe.running = true;
    }

    // ── internos ─────────────────────────────────────────────────

    // La contraseña, solo mientras PAM la pide. Se borra en cuanto se usa.
    property string pending: ""

    PamContext {
        id: pam

        // Relativa a este archivo: data/session/pam/lockscreen.
        configDirectory: "pam"
        config: "lockscreen"

        onResponseRequiredChanged: {
            if (!pam.responseRequired)
                return;
            // pam_unix pide una sola cosa. Si PAM pidiera otra (un segundo
            // factor que este archivo no tiene), no hay qué responderle.
            if (root.pending === "") {
                pam.abort();
                return;
            }
            pam.respond(root.pending);
            root.pending = "";
        }

        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success)
                root.succeeded();
            else if (result === PamResult.Failed || result === PamResult.MaxTries)
                root.failed();
            else
                root.errored(pam.message !== "" ? pam.message : "No se pudo revisar la contraseña.");
        }
    }

    Process {
        id: probe

        command: ["test", "-e", root.marker]
        onExited: exitCode => {
            if (exitCode === 0 && !root.locked) {
                console.log("[lock] la shell se reinició con la pantalla bloqueada: se vuelve a bloquear.");
                root.lock();
            }
        }
    }
}
