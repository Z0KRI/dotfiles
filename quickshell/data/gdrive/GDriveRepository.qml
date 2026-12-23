pragma Singleton

// pragma Singleton va en la primera línea (ver TaildropRepository).
//
// REPOSITORIO: tus cuentas de Google Drive. Lo único de la shell que habla con
// rclone, siempre por gdrive-accounts.sh, y con los servicios que las montan
// (gdrive@<remoto>.service, uno por cuenta).
//
//   list   qué cuentas hay y si están montadas. Es local: cada 5 s mientras
//          alguien mira.
//   info   el correo y el espacio. Pregunta a Google: al empezar a mirar, y
//          luego cada minuto.
//
// Los textos y qué se considera un problema los decide domain/gdrive/GDrive.qml.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: String(Quickshell.shellPath("data/gdrive/gdrive-accounts.sh"))
        .replace(/^file:\/\//, "")

    // [{ remote, state, path }]
    property var accounts: []
    property bool loaded: false

    // Por qué no se puede ni listar: "missing" (falta rclone) o "locked"
    // (rclone.conf cifrado y el llavero cerrado). "" = todo bien.
    property string listError: ""

    // La guía para conseguir el ID y el secreto.
    readonly property string guide: String(Quickshell.shellPath("data/gdrive/guia.html"))
        .replace(/^file:\/\//, "")

    // { remoto: { email, used, total, error } }
    property var details: ({})

    // ── quién mira ───────────────────────────────────────────────
    property int watchers: 0

    function watch(): void {
        root.watchers++;
        root.refresh();
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    function refresh(): void {
        if (!lister.running)
            lister.running = true;
    }

    // ── agregar, quitar, volver a entrar ─────────────────────────
    //
    // Una cosa a la vez. `action` es la del script: add, signin, start o
    // remove; "" si no hay nada en marcha.
    property string action: ""
    property string actionRemote: ""

    // `reason` es la palabra que da el script ("cancelled", "pending"…).
    signal finished(string action, string remote, bool ok, string reason)

    function run(action, remote, clientId, clientSecret): bool {
        if (worker.running)
            return false;
        root.action = action;
        root.actionRemote = remote;
        worker.input = (clientId ?? "") + "\n" + (clientSecret ?? "") + "\n";
        worker.command = ["bash", root.script, action, remote];
        worker.running = true;
        return true;
    }

    // Mata el script, que a su vez cierra rclone y quita lo que quedó a medias.
    function cancel(): void {
        worker.running = false;
    }

    Process {
        id: worker

        // El ID y el secreto van por la entrada estándar y no como argumentos
        // de este script.
        property string input: ""

        stdinEnabled: true
        stdout: StdioCollector {
            id: workerOut
        }
        onStarted: {
            worker.write(worker.input);
            worker.input = "";
        }
        onExited: (exitCode, exitStatus) => {
            const error = /^error\t(\w+)/m.exec(workerOut.text);
            const ok = exitCode === 0 && !error;
            const action = root.action;
            const remote = root.actionRemote;
            root.action = "";
            root.actionRemote = "";

            // Lo que se sabía de ella ya no vale.
            const details = Object.assign({}, root.details);
            if (ok)
                delete details[remote];
            root.details = details;
            root.refresh();
            root.finished(action, remote, ok, error ? error[1] : ok ? "" : "cancelled");
        }
    }

    // ── los procesos ─────────────────────────────────────────────

    Process {
        id: lister
        command: ["bash", root.script, "list"]
        stdout: StdioCollector {
            id: listerOut
        }
        onExited: (exitCode, exitStatus) => {
            const rows = listerOut.text.split("\n").map(line => line.split("\t"));
            root.listError = rows.find(row => row[0] === "error")?.[1] ?? "";
            const next = rows.filter(row => row.length === 3)
                .map(row => ({ remote: row[0], state: row[1], path: row[2] }));

            // Solo si cambió: asignar una lista igual volvería a crear las
            // filas cada 5 s.
            if (JSON.stringify(next) !== JSON.stringify(root.accounts))
                root.accounts = next;
            root.loaded = true;

            // Las que todavía no conocemos, ya.
            root.askNext(false);
        }
    }

    // Una cuenta a la vez.
    property var _queue: []

    function askNext(all): void {
        if (all)
            root._queue = root.accounts.map(account => account.remote);
        else if (root._queue.length === 0)
            root._queue = root.accounts.map(account => account.remote)
                .filter(remote => !root.details[remote]);
        if (asker.running || root._queue.length === 0)
            return;
        asker.remote = root._queue[0];
        root._queue = root._queue.slice(1);
        asker.running = true;
    }

    Process {
        id: asker

        property string remote: ""

        command: ["bash", root.script, "info", asker.remote]
        stdout: StdioCollector {
            id: askerOut
        }
        onExited: (exitCode, exitStatus) => {
            // Se parte de lo que ya se sabía: sin red, el correo se conserva.
            const info = Object.assign({}, root.details[asker.remote], { error: "" });
            for (const line of askerOut.text.split("\n")) {
                const cut = line.indexOf("\t");
                const key = line.slice(0, cut);
                const value = line.slice(cut + 1);
                if (key === "email" || key === "error") {
                    info[key] = value;
                } else if (key === "usage") {
                    try {
                        const usage = JSON.parse(value);
                        info.used = usage.used ?? 0;
                        info.total = usage.total ?? 0;
                    } catch (error) {
                        info.error = "offline";
                    }
                }
            }
            const next = Object.assign({}, root.details);
            next[asker.remote] = info;
            root.details = next;
            if (root._queue.length > 0)
                root.askNext(false);
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.watchers > 0
        onTriggered: root.refresh()
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.watchers > 0
        onTriggered: root.askNext(true)
    }
}
