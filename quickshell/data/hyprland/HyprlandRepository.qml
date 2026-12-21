pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property var lastActiveByWorkspace: ({})

    // El monitor enfocado (el que tiene el ratón con follow_mouse).
    readonly property string focusedMonitorName: Hyprland.focusedMonitor?.name ?? ""

    // `hasFullscreen` es propiedad del workspace en Quickshell 0.3, y
    // Quickshell la relee solo cuando Hyprland emite `fullscreen`: no hace
    // falta escuchar eventos a mano.
    readonly property bool focusedHasFullscreen:
        Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false

    function monitorFor(screen) {
        if (!screen)
            return null;

        return Hyprland.monitors.values.find(m => m.name === screen.name) ?? null;
    }

    function activeWorkspaceId(screen) {
        return root.monitorFor(screen)?.activeWorkspace?.id ?? -1;
    }

    function hasFullscreen(screen) {
        return root.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false;
    }

    function activeAppIdFor(screen) {
        const toplevel = root.activeWindowFor(screen);

        return toplevel?.wayland?.appId ?? toplevel?.lastIpcObject?.class ?? "";
    }

    function activeWindowFor(screen) {
        const workspace = root.monitorFor(screen)?.activeWorkspace;
        if (!workspace)
            return null;

        const windows = workspace.toplevels.values;
        if (windows.length === 0)
            return null;

        const focused = windows.find(w => w.activated);
        if (focused)
            return focused;

        const lastAddress = root.lastActiveByWorkspace[workspace.id];
        return windows.find(w => w.address === lastAddress) ?? windows[0];
    }

    // Todas las ventanas abiertas, en cualquier escritorio.
    readonly property var toplevels: Hyprland.toplevels.values

    // La clase (app id) de una ventana, la misma que ves en `hyprctl clients`.
    //
    // Siempre devuelve texto. La versión con `a ?? b ?? ""` dejó llegar
    // undefined a activeAppId en una recarga (Qt avisó "Unable to assign
    // [undefined] to QString"). Con comprobaciones explícitas y String() no
    // hay camino que no termine en un texto, venga como venga la ventana.
    function appIdOf(toplevel): string {
        if (!toplevel)
            return "";

        const id = toplevel.wayland?.appId || toplevel.lastIpcObject?.class;
        return id ? String(id) : "";
    }

    // La ventana que tiene el foco ahora. Una capa como Spotlight NO cuenta
    // como ventana: mientras está abierta, la activa sigue siendo la de abajo.
    readonly property string activeAppId: root.appIdOf(Hyprland.activeToplevel)

    // Enfoca una ventana, y su escritorio si está en otro.
    //
    // Primero por el protocolo de Wayland (foreign toplevel): no depende de
    // cómo se escriban los dispatchers. Pero Quickshell enlaza ese objeto un
    // instante después de que la ventana aparece; si todavía no está, va por
    // el dispatcher, con la sintaxis de la config Lua (la de los tests de
    // Hyprland). `address` llega sin el 0x de adelante.
    function focus(toplevel): void {
        if (!toplevel)
            return;

        if (toplevel.wayland) {
            toplevel.wayland.activate();
            return;
        }

        if (toplevel.address)
            Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + toplevel.address + "' })");
    }

    // ── Escritorios (Mission Control) ─────────────────────────────

    // Los escritorios normales de un monitor, por número. Fuera los
    // especiales (el scratchpad tiene id negativo).
    function workspacesOn(monitorName) {
        return Hyprland.workspaces.values
            .filter(ws => ws && ws.id > 0 && ws.monitor && ws.monitor.name === monitorName)
            .sort((a, b) => a.id - b.id);
    }

    // Todos los números en uso, en cualquier monitor.
    readonly property var workspaceIds: Hyprland.workspaces.values.map(ws => ws.id)

    // Ir a un escritorio. Si no existe, Hyprland lo crea en el monitor
    // enfocado. Con la sintaxis de la config Lua, la misma de keybindings.lua
    // (CONTROL + flechas): `workspace.activate()` de Quickshell manda la vieja.
    function focusWorkspace(id): void {
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(id) + " })");
    }

    // Mandar una ventana a otro escritorio SIN ir tras ella (follow = false):
    // lo usa Mission Control al arrastrar. `address` llega sin el 0x.
    function moveWindowTo(address, workspaceId): void {
        if (!address)
            return;
        Hyprland.dispatch("hl.dsp.window.move({ workspace = " + Number(workspaceId)
                          + ", follow = false, window = 'address:0x" + address + "' })");
    }

    // ── Ventanas flotantes (redimensionar desde las esquinas) ─────

    // Quickshell guarda la posición y el tamaño de cada ventana en
    // `lastIpcObject`, pero solo los relee cuando se lo pides: Hyprland no
    // avisa cuando una ventana se mueve o cambia de tamaño.
    function refreshWindows(): void {
        Hyprland.refreshToplevels();
    }

    // Las ventanas flotantes que se ven en un monitor (las de su escritorio
    // activo, más las fijadas), con su caja en coordenadas de ESA pantalla:
    // { address, x, y, width, height }. Sin las de pantalla completa.
    function floatingWindowsOn(screen) {
        const monitor = root.monitorFor(screen);
        const workspace = monitor?.activeWorkspace;
        if (!monitor || !workspace || workspace.hasFullscreen)
            return [];

        const out = [];
        for (const toplevel of Hyprland.toplevels.values) {
            const ipc = toplevel?.lastIpcObject;
            if (!ipc || !ipc.floating || ipc.fullscreen || ipc.hidden || ipc.mapped === false)
                continue;
            if (!ipc.at || !ipc.size)
                continue;

            const here = ipc.pinned ? ipc.monitor === monitor.id
                                    : ipc.workspace && ipc.workspace.id === workspace.id;
            if (!here)
                continue;

            out.push({
                address: String(toplevel.address).replace(/^0x/, ""),
                x: ipc.at[0] - screen.x,
                y: ipc.at[1] - screen.y,
                width: ipc.size[0],
                height: ipc.size[1]
            });
        }
        return out;
    }

    // Mover una ventana (dx, dy: cuánto, en píxeles) y darle un tamaño
    // exacto. Al agarrar la esquina de la izquierda o de arriba hay que hacer
    // las dos cosas, porque Hyprland agranda siempre hacia abajo a la derecha.
    //
    // El movimiento es RELATIVO a propósito: así no importa si Hyprland
    // cuenta las coordenadas desde el monitor o desde el escritorio entero.
    // Con la sintaxis de la config Lua, igual que keybindings.lua.
    function resizeWindow(address, dx, dy, width, height): void {
        if (!address)
            return;
        const window = "'address:0x" + address + "'";

        if (dx !== 0 || dy !== 0)
            Hyprland.dispatch("hl.dsp.window.move({ x = " + Math.round(dx) + ", y = " + Math.round(dy)
                              + ", relative = true, window = " + window + " })");
        Hyprland.dispatch("hl.dsp.window.resize({ x = " + Math.round(width) + ", y = " + Math.round(height)
                          + ", relative = false, window = " + window + " })");
    }

    function remember(toplevel) {
        const workspace = toplevel.workspace;
        if (!workspace || toplevel.address === "")
            return;

        const next = Object.assign({}, root.lastActiveByWorkspace);
        next[workspace.id] = toplevel.address;
        root.lastActiveByWorkspace = next;
    }

    // ── El PID de una ventana ──
    //
    // Para el menú de la app (tocar su nombre en la barra). Las ventanas de
    // Quickshell no traen el PID (lastIpcObject llega vacío hasta un
    // refresh), así que se le pregunta a hyprctl. La dirección se compara sin
    // el "0x" y en minúsculas: Quickshell y hyprctl no la escriben igual.
    // Responde con callback(pid); 0 si ya no está.
    function windowPid(address, callback): void {
        pidQuery.wanted = String(address ?? "").replace(/^0x/, "").toLowerCase();
        pidQuery.callback = callback;
        if (!pidQuery.running)
            pidQuery.running = true;
    }

    Process {
        id: pidQuery

        property string wanted: ""
        property var callback: null

        command: ["hyprctl", "clients", "-j"]

        stdout: StdioCollector {
            id: clientsJson

            onStreamFinished: {
                let pid = 0;
                try {
                    const client = JSON.parse(clientsJson.text).find(c =>
                        String(c.address).replace(/^0x/, "").toLowerCase() === pidQuery.wanted);
                    pid = client ? Number(client.pid) || 0 : 0;
                } catch (error) {
                    pid = 0;
                }

                const done = pidQuery.callback;
                pidQuery.callback = null;
                if (done)
                    done(pid);
            }
        }
    }

    Variants {
        model: Hyprland.toplevels.values

        Connections {
            id: tracker

            required property var modelData
            target: tracker.modelData

            function onActivatedChanged() {
                if (tracker.modelData.activated)
                    root.remember(tracker.modelData);
            }

            Component.onCompleted: {
                if (tracker.modelData.activated)
                    root.remember(tracker.modelData);
            }
        }
    }
}