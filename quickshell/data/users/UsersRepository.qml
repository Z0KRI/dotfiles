pragma Singleton

// pragma Singleton va en la primera línea (ver TaildropRepository).
//
// REPOSITORIO: las cuentas y los grupos de este equipo. Lo único que corre
// users.py (en esta carpeta; su cabecera dice quién hace cada cosa).
//
// Los datos de un cambio, contraseñas incluidas, van por la entrada estándar
// del script, no como argumentos, y se olvidan en cuanto se mandan.
//
// Los textos y las reglas son de domain/users/Users.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    readonly property string script: String(Quickshell.shellPath("data/users/users.py"))
        .replace(/^file:\/\//, "")

    // [{ name, fullName, admin, me, active, autologin, picture }]
    property var users: []
    // [{ name, members }]
    property var groups: []
    property bool canAutologin: false
    property bool loaded: false
    // La palabra del script si no se pudo leer ("service"…).
    property string listError: ""

    function refresh(): void {
        if (!lister.running)
            lister.running = true;
    }

    // Lo que se está cambiando ("" = nada). Uno a la vez.
    property string action: ""

    signal finished(string action, bool ok, string reason, string warning)

    // `purpose`: para la ventana de la contraseña ("crear la cuenta de Ana").
    function run(action: string, data: var, purpose: string): void {
        if (worker.running)
            return;
        root.action = action;
        if (purpose !== "")
            PolkitRepository.expect("Usuarios y grupos", purpose);
        worker.input = JSON.stringify(data) + "\n";
        worker.command = ["python3", "-I", root.script, action];
        worker.running = true;
    }

    Process {
        id: worker

        property string input: ""

        stdinEnabled: true
        stdout: StdioCollector {
            id: workerOut
        }
        onStarted: {
            worker.write(worker.input);
            worker.input = "";
        }
        onExited: {
            let answer = {};
            try {
                answer = JSON.parse(workerOut.text);
            } catch (error) {
                answer = { error: "failed" };
            }
            const action = root.action;
            root.action = "";
            // Si polkit no llegó a preguntar (aún se acordaba de ti), el aviso
            // no debe quedarse para la siguiente ventana.
            PolkitRepository.forget();
            root.refresh();
            root.finished(action, answer.ok === true, answer.error ?? "", answer.warning ?? "");
        }
    }

    Process {
        id: lister

        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector {
            id: listerOut
        }
        onExited: {
            let answer = {};
            try {
                answer = JSON.parse(listerOut.text);
            } catch (error) {
                answer = { error: "failed" };
            }
            root.listError = answer.error ?? "";
            // Solo si cambió: otra lista igual volvería a crear las filas.
            if (answer.ok) {
                if (JSON.stringify(answer.users) !== JSON.stringify(root.users))
                    root.users = answer.users;
                if (JSON.stringify(answer.groups) !== JSON.stringify(root.groups))
                    root.groups = answer.groups;
                root.canAutologin = answer.canAutologin;
            }
            root.loaded = true;
        }
    }
}
