// REPOSITORIO: las actualizaciones de tus dotfiles. Todo el trabajo lo hace
// update.sh, en la raíz del repo; aquí solo se le llama y se lee lo que dice.
//
//   - check():  `update.sh --status` → `status`. Busca en GitHub (git fetch)
//               y cuenta lo nuevo. No cambia nada de tu copia.
//   - apply():  `update.sh --apply`, SUELTO de la shell (setsid). Tiene que
//               ir suelto porque su último paso es `pkill qs; qs -d`: si
//               fuera hijo de esta shell, moriría con ella a medio camino.
//   - notify(): la notificación de que hay actualización. Va por notify-send,
//               como la de cualquier app, y así le tocan las mismas reglas (No
//               molestar, apagarla en Ajustes, el historial).
//   - `state`:  el archivo donde update.sh va escribiendo su avance
//               (~/.local/state/dotfiles/update). Como la shell se reinicia,
//               la nueva lo lee al arrancar y así sabe cómo terminó.
//
// Los dos hablan en líneas `clave=valor`; las claves que se repiten
// (commit, area, conflict, missing) llegan como listas. Entrega datos tal
// cual: qué significan y qué se enseña es de domain/system/SoftwareUpdate.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    // Lo último que contestó --status (vacío hasta la primera búsqueda).
    property var status: ({})
    readonly property bool checking: probe.running

    // El avance (o el final) del último --apply.
    property var state: ({})

    readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME")
                                         || Quickshell.env("HOME") + "/.local/state") + "/dotfiles/update"

    // La carpeta de la shell (~/.config/quickshell, un enlace a tu repo). Con
    // ella, git encuentra el repo aunque lo hayas clonado en otro lado.
    // (shellPath ya lo usa PairingRepository: "<carpeta>/." es la carpeta.)
    readonly property string shellDir: String(Quickshell.shellPath(".")).replace(/^file:\/\//, "")

    // Las claves que se repiten.
    readonly property var lists: ["commit", "area", "conflict", "missing"]

    function check(): void {
        if (!probe.running)
            probe.running = true;
    }

    // reopen: que Ajustes se vuelva a abrir en Actualización de software
    // cuando la shell nueva arranque.
    // auth: pedir antes tu contraseña (de noche no hay quien la escriba).
    function apply(reopen: bool, auth: bool): void {
        const repo = root.status.repo ?? "";
        if (repo === "")
            return;

        // Optimista: "Esperando tu contraseña…" ya, sin esperar al script.
        root.state = { state: auth ? "authorizing" : "fetching", at: String(Math.floor(Date.now() / 1000)) };

        settle.restart();

        // El script la pide con pkexec, que no dice para qué: se avisa aquí.
        if (auth)
            PolkitRepository.expect("Actualización de software", "instalar la actualización de tus dotfiles");

        Quickshell.execDetached(["setsid", "-f", "bash", repo + "/update.sh", "--apply"]
                                .concat(auth ? ["--auth"] : [])
                                .concat(reopen ? ["--reopen"] : []));
    }

    // Solo los paquetes que faltan: `update.sh --packages`, suelto igual que
    // apply() y por lo mismo (también reinicia la shell).
    function installPackages(reopen: bool): void {
        const repo = root.status.repo ?? "";
        if (repo === "")
            return;

        root.state = { state: "authorizing", at: String(Math.floor(Date.now() / 1000)) };
        settle.restart();
        PolkitRepository.expect("Actualización de software", "instalar los paquetes que faltan");
        Quickshell.execDetached(["setsid", "-f", "bash", repo + "/update.sh", "--packages"]
                                .concat(reopen ? ["--reopen"] : []));
    }

    // La tocaste (o su botón).
    signal notificationOpened()

    // `version` se apunta en $XDG_RUNTIME_DIR, que se vacía al apagar: de cada
    // versión se avisa una vez por encendido, aunque la shell se reinicie.
    function notify(version: string, title: string, body: string): void {
        if (notifier.running)
            return;
        notifier.command = ["bash", "-c",
            'command -v notify-send >/dev/null || exit 0\n'
            + 'seen="${XDG_RUNTIME_DIR:-/tmp}/z0-update-notified"\n'
            + '[ "$(cat "$seen" 2>/dev/null)" = "$1" ] && exit 0\n'
            + 'printf %s "$1" > "$seen"\n'
            // Con acciones, notify-send espera a que la toques o la cierres, y
            // escribe cuál fue. El ícono lo cambia NotificationTypes por el
            // símbolo de la shell.
            + 'exec notify-send -a "Actualización de software" -h string:image-path:software-update-available '
            + '-A default=Abrir -A open="Ver actualización" -- "$2" "$3"',
            "notify", version, title, body];
        notifier.running = true;
    }

    // Copia un texto al portapapeles (el comando para instalar paquetes).
    function copy(text: string): void {
        Quickshell.execDetached(["wl-copy", "--", text]);
    }

    // "a=1\nb=2\ncommit=x\ncommit=y" → { a: "1", b: "2", commit: ["x", "y"] }
    function parse(text: string): var {
        const out = {};
        for (const key of root.lists)
            out[key] = [];

        for (const line of String(text).split("\n")) {
            const at = line.indexOf("=");
            if (at <= 0)
                continue;

            const key = line.slice(0, at);
            const value = line.slice(at + 1);
            if (root.lists.indexOf(key) >= 0)
                out[key].push(value);
            else
                out[key] = value;
        }
        return out;
    }

    Process {
        id: probe

        // Busca el repo desde la carpeta de la shell y corre SU update.sh.
        // Si no hay repo (copiaste la shell a mano) o es de antes de que
        // existiera update.sh, se contesta igual, con un error que se entiende.
        command: ["bash", "-c",
            'root="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || {\n'
            + '  echo "error=not-a-repo"; echo "error_text=$1 no está dentro de un repositorio de git."; exit 0; }\n'
            + '[ -f "$root/update.sh" ] || {\n'
            + '  echo "error=no-script"; echo "repo=$root"; exit 0; }\n'
            + 'exec bash "$root/update.sh" --status',
            "update", root.shellDir]

        stdout: StdioCollector {
            onStreamFinished: root.status = root.parse(this.text)
        }
    }

    Process {
        id: notifier

        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() !== "")
                    root.notificationOpened();
            }
        }
    }

    // Lo optimista dura poco: a los 4 s manda lo que diga el archivo. Si el
    // script salió sin escribir nada (ya había otro corriendo), la página no
    // se queda esperando una contraseña que nadie va a pedir.
    Timer {
        id: settle

        interval: 4000
        onTriggered: stateView.reload()
    }

    // El archivo puede no existir (nunca has actualizado): entonces `state`
    // queda vacío. Al escribirse a medias puede leerse vacío un instante; eso
    // se ignora, y llega el texto completo en el siguiente aviso.
    FileView {
        id: stateView

        path: root.stateFile
        watchChanges: true
        printErrors: false

        onFileChanged: stateView.reload()
        onLoadFailed: root.state = {}
        onLoaded: {
            const parsed = root.parse(stateView.text());
            if (parsed.state !== undefined)
                root.state = parsed;
        }
    }
}
