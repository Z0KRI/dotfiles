pragma Singleton

// pragma Singleton va en la PRIMERA línea: el escáner de Quickshell solo lo
// busca en la cabecera, y la cabecera termina en la primera línea con llave.
//
// REPOSITORIO: Taildrop, el "AirDrop" de Tailscale. Lo único de la shell que
// habla con Tailscale; todo pasa por la CLI (`tailscale`) y por systemd.
//
// Cuatro cosas, cada una con su proceso:
//
//   1. ¿Recibe?    taildrop.service (de usuario, ver systemd/ en tus
//                  dotfiles). Se pregunta si corre, se arranca y se detiene,
//                  igual que BlueFerryRepository.
//
//   2. ¿Llegó algo? El servicio corre taildrop-receive.sh (aquí al lado),
//                  que por cada archivo escribe en el registro de systemd:
//                      wrote foto.jpg as /home/zokri/Downloads/foto.jpg (48213 bytes)
//                  y por cada CARPETA, ya descomprimida:
//                      unzipped Fotos as /home/zokri/Downloads/Fotos (1048576 bytes)
//                  Aquí se sigue ese registro (journalctl -f) y cada línea así
//                  se vuelve la señal `received`. Si la shell no está abierta,
//                  el archivo llega igual: solo te pierdes el aviso.
//
//   3. ¿A quién?   `tailscale file cp --targets`: tus dispositivos que pueden
//                  recibir, con su IP y si están en línea. Es la lista
//                  oficial: Taildrop solo manda entre aparatos TUYOS, y eso
//                  ya viene filtrado. `tailscale status --json` se lee aparte
//                  para lo que --targets no dice: el sistema de cada uno
//                  (iOS, macOS, windows…) para ponerle su ícono.
//
//   4. Mandar      taildrop-send.sh <ip> <rutas>: comprime cada carpeta en
//                  "Fotos (carpeta).zip" (Taildrop no manda carpetas) y
//                  luego `tailscale file cp <archivos> <ip>:`. La barra de progreso
//                  de la CLI solo se pinta si su salida es una TERMINAL
//                  (isatty). Por eso se corre dentro de `script`, que le
//                  inventa una (una "pseudo-terminal") y nos pasa lo que
//                  pinta: líneas que se reescriben con \r, como
//                      \r\e[K foto.jpg    1.20MiB    3.10MiB/s    45.00%    ETA 00:00:02
//                  De ahí sale el porcentaje.
//
// Qué se muestra, cuándo y cómo se agrupan los avisos lo decide
// domain/taildrop/Taildrop.qml. Aquí solo se pregunta y se ejecuta.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string unit: "taildrop.service"

    // shellPath puede traer file:// (ver AppCatalogRepository).
    readonly property string sendScript: String(Quickshell.shellPath("data/taildrop/taildrop-send.sh"))
        .replace(/^file:\/\//, "")
    readonly property string home: Quickshell.env("HOME")

    // ── estado ───────────────────────────────────────────────────

    // ¿Está el comando `tailscale`? Se averigua una vez, al arrancar.
    property bool installed: false
    property bool checked: false

    // ¿Corre taildrop.service?
    property bool receiving: false

    // El estado de tailscaled: "Running", "Stopped", "NeedsLogin",
    // "Starting"… o "Unreachable" si el demonio no contesta (apagado, o no
    // está instalado como servicio). "" = todavía no se sabe.
    property string backendState: ""

    // Este equipo, como lo ven tus otros dispositivos.
    property string selfName: ""

    // La cuenta con la que este equipo entró a Tailscale (su correo).
    property string loginName: ""

    // La versión de tailscaled (el demonio). Si es distinta de la del
    // comando, te faltó reiniciarlo después de actualizar.
    property string daemonVersion: ""

    // Adónde llegan los archivos: lo que diga xdg-user-dir (en español,
    // ~/Descargas). Es la MISMA cuenta que hace taildrop.service.
    property string downloadDir: root.home + "/Downloads"

    // La última línea de error del receptor ("file access denied" si falta
    // --operator, por ejemplo). Se limpia al llegar un archivo.
    property string receiveError: ""

    // Los destinos crudos de --targets, y lo que se sabe de cada IP por
    // `status`. Se juntan en `targets`.
    property var _rawTargets: []
    property var _peersByIp: ({})
    property bool targetsLoaded: false

    // [{ ip, name, online, os, hostName, lastSeen }]
    readonly property var targets: root._rawTargets.map(target => {
        const peer = root._peersByIp[target.ip] ?? {};
        return {
            ip: target.ip,
            name: target.name,
            online: target.online,
            os: peer.os ?? "",
            hostName: peer.hostName ?? target.name,
            lastSeen: target.lastSeen
        };
    })

    // ── envío en curso ───────────────────────────────────────────
    property bool sending: false
    // "zip" mientras comprime una carpeta, "send" ya mandando, "" al empezar.
    property string sendingStage: ""
    property var sendingFiles: []       // los nombres, en orden
    property int sendingIndex: 0        // cuál va
    property real sendingFileProgress: 0  // de 0 a 1, el que va
    // De 0 a 1, todos juntos. Cada archivo pesa lo mismo: no se sabe el
    // tamaño de los que faltan sin leerlos, y para una barra basta.
    readonly property real sendingProgress: root.sendingFiles.length > 0
        ? Math.min(1, (root.sendingIndex + root.sendingFileProgress) / root.sendingFiles.length)
        : 0
    property string _sendNote: ""

    // `folder`: llegó una carpeta (ya descomprimida en `path`).
    signal received(string name, string path, real size, bool folder)
    signal sendFinished(bool ok, string message)

    // ── recibir: encender y apagar ───────────────────────────────

    // Cuántos están mirando (el Centro de control o Ajustes abiertos, o la
    // isla eligiendo destino). Mientras haya alguno, se revisa cada 5 s.
    property int watchers: 0

    function watch(): void {
        root.watchers++;
        root.refresh();
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    function refresh(): void {
        if (!root.installed)
            return;
        if (!probe.running)
            probe.running = true;
        if (!status.running)
            status.running = true;
        if (!targetsProc.running)
            targetsProc.running = true;
    }

    function setReceiving(on): void {
        Quickshell.execDetached(["systemctl", "--user", on ? "start" : "stop", root.unit]);

        // Respuesta inmediata; la consulta real lo confirma después.
        root.receiving = on;
        if (on)
            root.receiveError = "";
        confirm.restart();
    }

    // ── mandar ───────────────────────────────────────────────────

    // Entre comillas simples para sh: lo de adentro va literal, sin
    // expandir $, espacios ni asteriscos. Una comilla simple dentro del
    // nombre se cierra, se escapa y se vuelve a abrir: ' → '\''
    function quote(text): string {
        return "'" + String(text).replace(/'/g, "'\\''") + "'";
    }

    function basename(path): string {
        return String(path).replace(/\/+$/, "").split("/").pop();
    }

    // `target` es la IP del dispositivo: un nombre puede repetirse, una IP no.
    function send(paths, target): bool {
        if (root.sending || paths.length === 0 || target === "")
            return false;

        // taildrop-send.sh comprime las carpetas y llama a la CLI. Va con
        // `bash` delante para no depender del permiso de ejecución.
        const line = "bash " + root.quote(root.sendScript) + " " + root.quote(target) + " "
            + paths.map(path => root.quote(path)).join(" ");

        root.sendingFiles = paths.map(path => root.basename(path));
        root.sendingIndex = 0;
        root.sendingFileProgress = 0;
        root.sendingStage = "";
        root._sendNote = "";
        root.sending = true;

        // script -q (sin su cabecera) -f (sin búfer) -e (sale con el código
        // del comando) -c <comando>; /dev/null es el archivo donde script
        // guardaría la sesión: no la queremos.
        sender.command = ["script", "-qfec", line, "/dev/null"];
        sender.running = true;
        return true;
    }

    function cancelSend(): void {
        if (sender.running)
            sender.running = false;
    }

    // Una línea de lo que pinta `tailscale file cp`, ya sin \r.
    function readSendLine(raw): void {
        // Los códigos de terminal (\e[K = borra hasta el final de la línea)
        // y el salto de línea que la terminal pone antes de cada \r.
        const text = String(raw).replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\n/g, "").trim();
        if (text === "")
            return;

        // taildrop-send.sh comprimiendo una carpeta: "# comprimiendo Fotos".
        const zipping = /^#\s*comprimiendo (.+)$/.exec(text);
        if (zipping) {
            root.sendingStage = "zip";
            const at = root.sendingFiles.indexOf(zipping[1], root.sendingIndex);
            if (at >= 0)
                root.sendingIndex = at;
            root.sendingFileProgress = 0;
            return;
        }

        // Progreso: "<nombre>    <tamaño>    <velocidad>    45.00%    ETA …"
        // Una carpeta sale como "Fotos (carpeta).zip": se busca como "Fotos".
        const percent = /(\d+(?:\.\d+)?)%\s+ETA/.exec(text);
        if (percent) {
            if (root.sendingStage !== "send") {
                // Al pasar de comprimir a mandar se empieza por el primero.
                root.sendingStage = "send";
                root.sendingIndex = 0;
            }
            const name = text.split(/\s{4,}/)[0].replace(/ \(carpeta\)\.zip$/, "");
            const at = root.sendingFiles.indexOf(name, root.sendingIndex);
            if (at > root.sendingIndex) {
                root.sendingIndex = at;
                root.sendingFileProgress = 0;
            }
            root.sendingFileProgress = Math.min(1, Number(percent[1]) / 100);
            return;
        }

        // Lo demás: avisos ("# warning: iphone is reportedly offline; trying
        // anyway") o el error con el que la CLI termina. Se queda el último.
        root._sendNote = text.replace(/^#\s*/, "");
    }

    // ── los procesos ─────────────────────────────────────────────

    Process {
        id: which
        command: ["sh", "-c", "command -v tailscale >/dev/null"]
        onExited: (exitCode, exitStatus) => {
            root.installed = exitCode === 0;
            root.checked = true;
            if (root.installed) {
                root.refresh();
                journal.running = true;
            }
        }
    }

    Process {
        id: downloads
        command: ["xdg-user-dir", "DOWNLOAD"]
        stdout: StdioCollector {
            id: downloadsOut
        }
        onExited: (exitCode, exitStatus) => {
            const dir = downloadsOut.text.trim();
            if (exitCode === 0 && dir !== "")
                root.downloadDir = dir;
        }
    }

    // "is-active --quiet" no imprime nada: sale con 0 si el servicio corre.
    Process {
        id: probe
        command: ["systemctl", "--user", "is-active", "--quiet", root.unit]
        onExited: (exitCode, exitStatus) => {
            root.receiving = exitCode === 0;
        }
    }

    Process {
        id: status
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            id: statusOut
        }
        onExited: (exitCode, exitStatus) => {
            let data = null;
            try {
                data = JSON.parse(statusOut.text);
            } catch (error) {
                data = null;
            }

            // Sin JSON: tailscaled no contestó ("failed to connect to local
            // tailscaled").
            if (exitCode !== 0 && !data) {
                root.backendState = "Unreachable";
                return;
            }
            if (!data)
                return;

            root.backendState = data.BackendState ?? "";
            root.daemonVersion = String(data.Version ?? "").split("-")[0];

            const self = data.Self ?? {};
            root.selfName = self.HostName ?? "";
            root.loginName = data.User?.[self.UserID]?.LoginName ?? "";

            const byIp = {};
            const peers = data.Peer ?? {};
            for (const key in peers) {
                const peer = peers[key];
                for (const ip of (peer.TailscaleIPs ?? []))
                    byIp[ip] = { os: peer.OS ?? "", hostName: peer.HostName ?? "" };
            }
            root._peersByIp = byIp;
        }
    }

    // Una línea por destino, separada con tabuladores:
    //   100.101.102.103 <tab> iphone-de-david
    //   100.101.102.104 <tab> laptop <tab> offline; last seen 3h0m0s ago
    Process {
        id: targetsProc
        command: ["tailscale", "file", "cp", "--targets"]
        stdout: StdioCollector {
            id: targetsOut
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root._rawTargets = [];
                root.targetsLoaded = true;
                return;
            }

            const list = [];
            for (const line of targetsOut.text.split("\n")) {
                const parts = line.split("\t");
                if (parts.length < 2 || parts[0].trim() === "")
                    continue;

                const detail = (parts[2] ?? "").trim();
                const seen = /last seen (.+) ago/.exec(detail);
                list.push({
                    ip: parts[0].trim(),
                    name: parts[1].trim(),
                    online: detail === "",
                    lastSeen: seen ? seen[1] : ""
                });
            }
            root._rawTargets = list;
            root.targetsLoaded = true;
        }
    }

    // El registro del receptor. `-n 0`: nada de lo viejo, solo lo que llegue
    // de aquí en adelante. `-o cat`: el mensaje solo, sin fecha ni nombre.
    //
    // Sigue aunque el servicio esté apagado: cuando lo enciendas, sus líneas
    // empiezan a caer aquí sin hacer nada más.
    Process {
        id: journal
        command: ["journalctl", "--user", "-u", root.unit, "-f", "-n", "0", "-o", "cat"]

        stdout: SplitParser {
            onRead: line => {
                // A veces viene pegada detrás de "waiting for file...", que
                // la CLI escribe sin salto de línea: por eso no se ancla al
                // principio. El nombre es lo más corto posible hasta " as /"
                // (la ruta siempre empieza con /). "unzipped" = carpeta.
                const wrote = /(wrote|unzipped) (.*?) as (\/.*) \((\d+) bytes\)\s*$/.exec(line);
                if (wrote) {
                    root.receiveError = "";
                    root.received(wrote[2], wrote[3], Number(wrote[4]), wrote[1] === "unzipped");
                    return;
                }

                const text = line.replace(/^waiting for file\.\.\./, "").trim();
                if (text === "" || /^moved \d+\/\d+ files/.test(text))
                    return;

                root.receiveError = text;
            }
        }
    }

    // Si journalctl se cae (o se reinició el registro), se vuelve a enganchar.
    Timer {
        interval: 5000
        repeat: true
        running: root.installed && !journal.running
        onTriggered: journal.running = true
    }

    Process {
        id: sender

        // `script -c` corre el comando con TU shell ($SHELL). Si es fish o
        // zsh, las comillas de `quote()` (que son de sh) podrían leerse
        // distinto; con sh se leen siempre igual.
        environment: ({ SHELL: "/bin/sh" })

        stdout: SplitParser {
            splitMarker: "\r"
            onRead: data => root.readSendLine(data)
        }

        onExited: (exitCode, exitStatus) => {
            const ok = exitCode === 0;
            const note = root._sendNote;
            root.sending = false;
            root.sendingStage = "";
            root.sendingFileProgress = ok ? 1 : root.sendingFileProgress;
            root.sendFinished(ok, ok ? "" : note);
        }
    }

    // Tras encender o apagar, confirmar con el estado real.
    Timer {
        id: confirm
        interval: 1500
        onTriggered: root.refresh()
    }

    // Mientras alguien mira, revisar de vez en cuando.
    Timer {
        interval: 5000
        repeat: true
        running: root.watchers > 0 && root.installed
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        which.running = true;
        downloads.running = true;
    }
}
