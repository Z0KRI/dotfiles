pragma Singleton

// REPOSITORIO: logind (systemd), lo que se entera de que la computadora se
// va a dormir.
//
// Al cerrar la tapa de la laptop (o elegir Suspender, o picar el botón de
// encendido) NO pasa por la shell: logind suspende directo. Para poder
// bloquear antes, la shell hace lo mismo que hypridle:
//
// 1. Pide a logind un "inhibidor de retraso" (systemd-inhibit --mode=delay).
//    No impide dormir: solo le dice a logind "antes de suspender, avísame y
//    espérame un momento" (como mucho InhibitDelayMaxSec, 5 s de fábrica).
//
// 2. Escucha las señales de logind (gdbus monitor):
//      PrepareForSleep (true)   → está por dormirse: hay que bloquear
//      PrepareForSleep (false)  → despertó
//      Session.Lock             → alguien pidió `loginctl lock-session`
//
// 3. Cuando la pantalla ya quedó bloqueada, suelta el inhibidor (release) y
//    logind suspende. Al despertar lo vuelve a pedir.
//
// Así, al abrir la tapa la pantalla ya está bloqueada: no se alcanza a ver
// el escritorio ni un instante.
//
// Session.Unlock (`loginctl unlock-session`) se ignora a propósito: solo se
// desbloquea con la contraseña.
//
// No arranca solo: lo enciende modules/lock (start), para que la vista
// previa de la pantalla de bloqueo no pida un inhibidor también.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool watching: false

    // Tenemos el inhibidor: logind nos va a esperar antes de dormir.
    readonly property bool holding: inhibitor.running

    signal preparingForSleep()
    signal resumed()
    signal lockRequested()

    function start(): void {
        root.watching = true;
        root.wantHold = true;
    }

    // Ya se puede dormir.
    function release(): void {
        root.wantHold = false;
    }

    // ── internos ─────────────────────────────────────────────────

    property bool wantHold: false

    // La ruta de NUESTRA sesión en logind, para no hacer caso del
    // lock-session de otra (otro usuario en otra TTY). logind escapa el id:
    // "2" → "_32" (un número al principio no se permite en una ruta de D-Bus).
    readonly property string sessionPath: {
        const id = Quickshell.env("XDG_SESSION_ID") || "";
        if (id === "")
            return "";
        let escaped = "";
        for (let i = 0; i < id.length; i++) {
            const c = id[i];
            const alnum = /[A-Za-z0-9]/.test(c);
            const digitFirst = i === 0 && /[0-9]/.test(c);
            escaped += alnum && !digitFirst ? c : "_" + c.charCodeAt(0).toString(16).padStart(2, "0");
        }
        return "/org/freedesktop/login1/session/" + escaped;
    }

    // `cat` se queda leyendo la entrada; cuando la shell suelta el proceso (o
    // se cae), la entrada se cierra, cat termina y con él el inhibidor. Así
    // no queda nada colgado.
    Process {
        id: inhibitor

        command: ["systemd-inhibit", "--what=sleep", "--mode=delay",
            "--who=Tu shell", "--why=Bloquear la pantalla antes de suspender", "cat"]
        running: root.watching && root.wantHold
        stdinEnabled: true
    }

    // stdbuf: gdbus escribe por línea solo en una terminal; en un tubo junta
    // varias y las señales llegarían tarde.
    Process {
        id: monitor

        command: ["stdbuf", "-oL", "gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        running: root.watching

        stdout: SplitParser {
            // Una línea por señal, por ejemplo:
            //   /org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep (true,)
            //   /org/freedesktop/login1/session/_32: org.freedesktop.login1.Session.Lock ()
            onRead: line => {
                if (line.includes(".Manager.PrepareForSleep (")) {
                    if (line.includes("(true"))
                        root.preparingForSleep();
                    else {
                        root.wantHold = true;
                        root.resumed();
                    }
                    return;
                }
                if (line.includes(".Session.Lock (")) {
                    const path = line.split(":")[0];
                    if (root.sessionPath === "" || path === root.sessionPath)
                        root.lockRequested();
                }
            }
        }

        onExited: (code, status) => {
            if (root.watching) {
                console.warn("[sleep] gdbus monitor terminó (" + code + "); se vuelve a escuchar en 2 s.");
                retry.restart();
            }
        }
    }

    Timer {
        id: retry

        interval: 2000
        onTriggered: monitor.running = root.watching
    }
}
