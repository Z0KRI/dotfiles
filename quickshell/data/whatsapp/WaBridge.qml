pragma Singleton

// El ÚNICO archivo que habla con wa-bridge. Capa de datos: transporte y nada
// más. Es el gemelo de PhoneBridge, pero para WhatsApp.
//
// Igual que con BlueFerry, Quickshell no tiene cliente D-Bus genérico, así que
// un ejecutable puente habla JSON por líneas: una petición por línea, una
// respuesta por línea. Aquí se arranca `wa-bridge bridge`, que relevua esas
// líneas al demonio por su socket.
//
// El demonio (systemctl --user wa-bridge) es quien mantiene la sesión de
// WhatsApp viva y recibe los mensajes. El puente de aquí solo hace falta para
// pedirle cosas (responder, listar chats, el QR), así que arranca con la
// primera petición y se apaga solo tras un rato sin uso.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // wa-bridge se instala en ~/.local/bin (build.sh). El subcomando `bridge`
    // es el modo relevo.
    readonly property string executable: Quickshell.env("HOME") + "/.local/bin/wa-bridge"

    // ¿se puede usar? = está instalado. Si no está, responder se apaga solo en
    // lugar de dar errores.
    property bool installed: false

    readonly property int idleTimeout: 120000

    property int _nextId: 1
    property var _pending: ({})
    property var _outbox: []

    // ── pedir ─────────────────────────────────────────────────────
    function call(method, args, onOk, onFail) {
        const id = root._nextId++;

        root._pending[id] = {
            ok: onOk || null,
            fail: onFail || null
        };

        const line = JSON.stringify({ id: id, method: method, args: args || {} }) + "\n";

        idle.stop();

        if (bridge.running) {
            bridge.write(line);
        } else {
            root._outbox = root._outbox.concat([line]);
            bridge.running = true;
        }

        return id;
    }

    // ── recibir ───────────────────────────────────────────────────
    function _line(text): void {
        let payload = null;

        try {
            payload = JSON.parse(text);
        } catch (error) {
            return;
        }

        // Los eventos no llevan id (hoy nadie los usa: los mensajes llegan por
        // el bus como notificaciones).
        if (typeof payload.event === "string")
            return;

        const waiting = root._pending[payload.id];
        delete root._pending[payload.id];

        if (Object.keys(root._pending).length === 0)
            idle.restart();

        if (payload.ok === true) {
            if (waiting && waiting.ok)
                waiting.ok(payload.result);
            return;
        }

        if (waiting && waiting.fail)
            waiting.fail(payload.error || "la petición a wa-bridge falló");
    }

    // ¿Está instalado? Una sola vez, al arrancar.
    Process {
        command: ["test", "-x", root.executable]
        running: true
        onExited: (exitCode, exitStatus) => root.installed = exitCode === 0
    }

    Process {
        id: bridge

        command: [root.executable, "bridge"]
        stdinEnabled: true

        stdout: SplitParser {
            onRead: function (line) { root._line(line); }
        }

        onStarted: {
            const lines = root._outbox;
            root._outbox = [];
            for (let i = 0; i < lines.length; ++i)
                bridge.write(lines[i]);
        }

        onExited: function (code, status) {
            idle.stop();

            const ids = Object.keys(root._pending);
            for (let i = 0; i < ids.length; ++i) {
                const waiting = root._pending[ids[i]];
                if (waiting && waiting.fail)
                    waiting.fail("el puente de wa-bridge se cerró");
            }

            root._pending = ({});
            root._outbox = [];
        }
    }

    Timer {
        id: idle
        interval: root.idleTimeout
        onTriggered: bridge.running = false
    }
}
