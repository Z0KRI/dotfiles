pragma Singleton

// pragma Singleton va en la primera línea (ver TaildropRepository).
//
// CASO DE USO: Taildrop como el AirDrop de tu shell.
//
// Reglas:
//
//   Recibir
//   - "Activo" = taildrop.service corre: lo que te mandes cae en Descargas.
//   - Varios archivos que llegan juntos son UN aviso ("Recibiste 3 archivos"),
//     no tres: se espera un momento a que termine de llegar la tanda.
//
//   Mandar (dos caminos, una sola hoja: la isla con tus dispositivos)
//   - Archivos o carpetas. Las carpetas viajan comprimidas y del otro lado
//     se descomprimen solas (data/taildrop/taildrop-send.sh y -receive.sh).
//   - Clic derecho en Nautilus › Enviar con Tailscale: llegan los archivos
//     (`pick`) y la isla se abre para que elijas a quién.
//   - Arrastrar archivos a la isla: al acercarlos se abre la isla (`dragEnter`)
//     y los sueltas sobre el dispositivo. Si los sueltas en otra parte de la
//     isla, se quedan esperando a que hagas clic en uno.
//   - Si te arrepientes y te llevas el arrastre, la isla se cierra sola.
//   - Un envío a la vez; lo que pidas mientras tanto se forma en la fila.
//
// Lo que se ve (la isla, el Centro de control, Ajustes) solo lee de aquí.

import QtQuick
import Quickshell
import qs.data.system
import qs.data.taildrop

Singleton {
    id: root

    // ── estado ───────────────────────────────────────────────────

    readonly property bool installed: TaildropRepository.installed
    readonly property bool checked: TaildropRepository.checked
    readonly property bool receiving: TaildropRepository.receiving
    readonly property string backendState: TaildropRepository.backendState

    // Conectado a tu tailnet. "" (todavía no se sabe) cuenta como sí, para que
    // la isla no diga "desconectado" durante el primer medio segundo.
    readonly property bool connected: root.backendState === "Running" || root.backendState === ""

    readonly property string selfName: TaildropRepository.selfName
    readonly property string accountName: TaildropRepository.loginName
    readonly property string daemonVersion: TaildropRepository.daemonVersion
    readonly property string downloadDir: TaildropRepository.downloadDir

    // El nombre de la carpeta, para decirlo en texto ("Descargas").
    readonly property string downloadName: TaildropRepository.basename(root.downloadDir)

    // Qué le pasa a Tailscale, en una línea, o "" si nada.
    readonly property string problem: {
        if (!root.installed)
            return root.checked ? "Tailscale no está instalado" : "";
        switch (root.backendState) {
        case "Unreachable":
            return "tailscaled no está corriendo";
        case "NeedsLogin":
        case "NeedsMachineAuth":
            return "Inicia sesión en Tailscale";
        case "Stopped":
            return "Tailscale está apagado";
        case "Starting":
            return "Tailscale está conectando…";
        }
        return "";
    }

    // El receptor no puede: casi siempre es que falta --operator.
    readonly property string receiveProblem: {
        const error = TaildropRepository.receiveError;
        if (error === "")
            return "";
        if (/access denied/i.test(error))
            return "Tailscale no te deja recibir sin sudo: falta sudo tailscale set --operator=$USER";
        return error;
    }

    // La línea de abajo de la píldora del Centro de control.
    readonly property string status: {
        if (!root.installed)
            return root.checked ? "No instalado" : "";
        if (!root.receiving)
            return "Recepción desactivada";
        if (root.problem !== "")
            return root.problem;
        if (root.receiveProblem !== "")
            return "Sin permiso para recibir";
        return "Recibiendo en " + root.downloadName;
    }

    // ── tus dispositivos ─────────────────────────────────────────
    //
    // Los de --targets, con lo que hace falta para dibujarlos: qué TIPO de
    // aparato es, su sistema y su estado en texto. Primero los que están en
    // línea. El ícono de cada tipo no vive aquí, es apariencia:
    // Theme.systemIcons.taildrop.device[kind].

    // "phone", "tablet", "laptop", "desktop" o "tv". Tailscale dice el sistema
    // pero no la forma del aparato; el nombre suele delatarla ("ipad",
    // "macbook", "thinkpad"), y si no, se adivina por el sistema.
    function kindFor(os, name): string {
        const text = String(name).toLowerCase();

        if (os === "iOS")
            return /ipad/.test(text) ? "tablet" : "phone";
        if (os === "android")
            return /tab|pad/.test(text) ? "tablet" : "phone";
        if (os === "tvOS")
            return "tv";
        if (os === "macOS")
            return /imac|mini|studio/.test(text) ? "desktop" : "laptop";
        if (/laptop|book|thinkpad|xps|zenbook|zephyrus|vivobook|ideapad|latitude/.test(text))
            return "laptop";
        return "desktop";
    }

    function systemName(os, name): string {
        const text = String(name).toLowerCase();
        switch (os) {
        case "iOS":
            return /ipad/.test(text) ? "iPad" : "iPhone";
        case "macOS":
            return "Mac";
        case "tvOS":
            return "Apple TV";
        case "android":
            return "Android";
        case "windows":
            return "Windows";
        case "linux":
            return "Linux";
        }
        return "";
    }

    // "3h0m0s" (como lo dice Go) → "hace 3 h".
    function ago(duration): string {
        if (!duration)
            return "";
        const hours = Number((/(\d+)h/.exec(duration) ?? [0, 0])[1]);
        const minutes = Number((/(\d+)m/.exec(duration) ?? [0, 0])[1]);
        if (hours >= 48)
            return "hace " + Math.floor(hours / 24) + " días";
        if (hours >= 24)
            return "hace 1 día";
        if (hours >= 1)
            return "hace " + hours + " h";
        if (minutes >= 1)
            return "hace " + minutes + " min";
        return "hace un momento";
    }

    readonly property var devices: TaildropRepository.targets
        .map(target => ({
            ip: target.ip,
            name: target.name,
            online: target.online,
            kind: root.kindFor(target.os, target.hostName + " " + target.name),
            system: root.systemName(target.os, target.hostName + " " + target.name),
            state: target.online
                ? "En línea"
                : (target.lastSeen ? "Visto " + root.ago(target.lastSeen) : "Desconectado")
        }))
        .sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name))

    readonly property int onlineCount: root.devices.filter(device => device.online).length
    readonly property bool devicesLoaded: TaildropRepository.targetsLoaded

    // ── recibir ──────────────────────────────────────────────────

    function setReceiving(on): void {
        TaildropRepository.setReceiving(on);
    }

    function toggleReceiving(): void {
        root.setReceiving(!root.receiving);
    }

    function watch(): void {
        TaildropRepository.watch();
    }

    function unwatch(): void {
        TaildropRepository.unwatch();
    }

    // Una tanda: { paths: [...], names: [...], folders: [bool…], count,
    // folderCount, size }.
    signal received(var batch)

    property var _arriving: []

    Connections {
        target: TaildropRepository

        function onReceived(name, path, size, folder) {
            root._arriving = root._arriving.concat([{ name: name, path: path, size: size, folder: folder }]);
            settle.restart();
        }

        function onSendFinished(ok, message) {
            root._finish(ok, message);
        }
    }

    // La CLI mueve los archivos de una tanda uno tras otro, en milisegundos.
    // Se espera un poco a que deje de llegar para avisar una sola vez.
    Timer {
        id: settle
        interval: 900
        onTriggered: {
            const files = root._arriving;
            root._arriving = [];
            if (files.length === 0)
                return;

            root.received({
                paths: files.map(file => file.path),
                names: files.map(file => file.name),
                folders: files.map(file => file.folder),
                count: files.length,
                folderCount: files.filter(file => file.folder).length,
                size: files.reduce((total, file) => total + file.size, 0)
            });
        }
    }

    function open(path): void {
        OpenerRepository.openFile(path);
    }

    function reveal(path): void {
        OpenerRepository.reveal(path);
    }

    function openFolder(path): void {
        OpenerRepository.openFolder(path);
    }

    function openDownloads(): void {
        OpenerRepository.openFolder(root.downloadDir);
    }

    // ── elegir a quién ───────────────────────────────────────────

    // La isla está enseñando tus dispositivos.
    property bool picking: false

    // …y se abrió porque vienes arrastrando algo (todavía no sueltas).
    property bool dragging: false

    // Lo que espera destino: lo de Nautilus, o lo que soltaste fuera de un
    // dispositivo.
    property var pending: []

    onPickingChanged: {
        if (root.picking)
            TaildropRepository.watch();
        else
            TaildropRepository.unwatch();
    }

    function pathsFromUrls(urls): var {
        const paths = [];
        for (let i = 0; i < urls.length; ++i) {
            const url = String(urls[i]);
            if (url.startsWith("file://"))
                paths.push(decodeURIComponent(url.slice("file://".length)));
        }
        return paths;
    }

    // Desde Nautilus (por IPC) o de quien tenga rutas en la mano.
    function pick(paths): void {
        const files = paths.filter(path => String(path).trim() !== "");
        if (files.length === 0)
            return;

        if (!root.installed) {
            root._report(false, "", files.length, "Tailscale no está instalado");
            return;
        }

        root.pending = files;
        root.dragging = false;
        root.picking = true;
        idle.restart();
    }

    function cancel(): void {
        root.picking = false;
        root.dragging = false;
        root.pending = [];
        root._zones = ({});
        dragGone.stop();
        idle.stop();
    }

    // ── el arrastre ──────────────────────────────────────────────
    //
    // Varias zonas sienten el arrastre: la franja de arriba del marco (para
    // abrir la isla aunque no haya nada en ella), el cuerpo de la isla y cada
    // dispositivo. Al pasar de una a otra, la de antes dice "salí" y la nueva
    // "entré" casi a la vez, en cualquier orden. Por eso se llevan las cuentas
    // por nombre y la isla solo se cierra si NADIE tiene el arrastre durante
    // un momento.
    property var _zones: ({})

    function dragEnter(zone): void {
        if (!root.installed)
            return;

        const zones = Object.assign({}, root._zones);
        zones[zone] = true;
        root._zones = zones;
        dragGone.stop();

        if (!root.picking) {
            root.pending = [];
            root.dragging = true;
            root.picking = true;
        }
    }

    function dragLeave(zone): void {
        const zones = Object.assign({}, root._zones);
        delete zones[zone];
        root._zones = zones;

        if (Object.keys(zones).length === 0 && root.dragging)
            dragGone.restart();
    }

    // Soltaste. Sobre un dispositivo, se manda ya; en otra parte de la isla,
    // se queda esperando a que elijas.
    function drop(paths, device): void {
        root._zones = ({});
        dragGone.stop();

        if (paths.length === 0) {
            root.cancel();
            return;
        }

        if (device) {
            root.sendTo(device, paths);
            return;
        }

        root.pending = paths;
        root.dragging = false;
        root.picking = true;
        idle.restart();
    }

    // Te llevaste el arrastre sin soltarlo.
    Timer {
        id: dragGone
        interval: 700
        onTriggered: {
            if (root.dragging)
                root.cancel();
        }
    }

    // Con la hoja abierta y sin hacer nada, se cierra sola.
    Timer {
        id: idle
        interval: 45000
        onTriggered: root.cancel()
    }

    // ── mandar ───────────────────────────────────────────────────

    // Lo que va saliendo: { device, names, count } o null.
    property var job: null
    property var _queue: []

    readonly property real progress: TaildropRepository.sendingProgress

    // Comprimiendo una carpeta antes de mandarla (sin porcentaje todavía).
    readonly property bool compressing: TaildropRepository.sendingStage === "zip"

    // { ok, device, count, message } de cada envío que termina.
    signal finished(var result)

    function sendTo(device, paths): void {
        const files = paths ?? root.pending;

        // Un clic en un dispositivo mientras arrastras (sin archivos todavía)
        // no hace nada.
        if (!device || files.length === 0)
            return;

        root.picking = false;
        root.dragging = false;
        root.pending = [];
        root._zones = ({});
        idle.stop();

        root._queue = root._queue.concat([{ device: device, paths: files }]);
        root._next();
    }

    // Lo cortaste tú: el aviso no debe decir "falló".
    property bool _cancelled: false

    function cancelSend(): void {
        root._queue = [];
        if (root.job !== null) {
            root._cancelled = true;
            TaildropRepository.cancelSend();
        }
    }

    function _next(): void {
        if (root.job !== null || root._queue.length === 0)
            return;

        const next = root._queue[0];
        root._queue = root._queue.slice(1);

        root.job = {
            device: next.device,
            names: next.paths.map(path => TaildropRepository.basename(path)),
            count: next.paths.length
        };

        if (!TaildropRepository.send(next.paths, next.device.ip)) {
            root._finish(false, "No se pudo empezar el envío");
        }
    }

    function _finish(ok, message): void {
        const job = root.job;
        const cancelled = root._cancelled;
        root.job = null;
        root._cancelled = false;

        if (job)
            root._report(ok, job.device.name, job.count,
                         ok ? "" : cancelled ? "Envío cancelado" : root._explain(message, job.device));

        root._next();
    }

    function _report(ok, deviceName, count, message): void {
        root.finished({ ok: ok, device: deviceName, count: count, message: message });
    }

    // El error de la CLI, en cristiano.
    function _explain(message, device): string {
        const text = String(message ?? "");
        if (/access denied/i.test(text))
            return "Falta permiso: sudo tailscale set --operator=$USER";
        if (/directories not supported/i.test(text))
            return "Esa carpeta no se pudo preparar para enviar";
        if (/bsdtar|no space left/i.test(text))
            return "No se pudo comprimir la carpeta";
        if (/offline|not replying|timeout|deadline/i.test(text))
            return device.name + " no responde";
        if (/no matching peer|unknown|not found/i.test(text))
            return "Ese dispositivo ya no está en tu Tailscale";
        if (text === "")
            return "No se pudo enviar";
        return text;
    }
}
