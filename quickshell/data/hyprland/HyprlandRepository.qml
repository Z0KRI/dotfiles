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

    // La escala del monitor enfocado (1.2 = todo un 20 % más grande).
    readonly property real focusedMonitorScale: Hyprland.focusedMonitor?.scale ?? 1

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

    // La ventana activa, para poner algo encima de ella (el indicador de
    // Bloq Mayús): { pid, x, y, width, height } en el escritorio, o null.
    // Como todo lastIpcObject, está tan fresca como la última lectura.
    function activeWindow() {
        const ipc = Hyprland.activeToplevel?.lastIpcObject;
        if (!ipc || !ipc.at || !ipc.size)
            return null;
        return { pid: ipc.pid, x: ipc.at[0], y: ipc.at[1], width: ipc.size[0], height: ipc.size[1] };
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

    // Darle a una flotante el tamaño de `box` SIN que se mueva la esquina
    // contraria a la que agarraste. `box` va en coordenadas de `screen`, como
    // las da floatingWindowsOn, y su esquina contraria es la que se queda
    // (growsRight / growsDown: hacia dónde crece, o sea, qué esquina
    // agarraste).
    //
    // Por qué no basta con "mover + redimensionar":
    //   - Hyprland (0.57) agranda una flotante desde su CENTRO, no hacia
    //     abajo a la derecha.
    //   - La app puede negarse a un tamaño (su mínimo), y Hyprland se lo
    //     aplica un instante DESPUÉS, también desde el centro.
    // Así que no se adivina dónde va a quedar. Una función Lua, en UN solo
    // dispatch, pide el tamaño y luego lee el que de verdad quedó (w.size ya
    // viene actualizado en la misma llamada) para mover la ventana lo justo y
    // dejar la esquina contraria en su sitio. Todo pasa antes de que Hyprland
    // pinte el siguiente cuadro: con dos dispatch separados se colaba un
    // cuadro en medio y la ventana temblaba.
    //
    // Su sitio es el de `box`, que no cambia en todo el arrastre: NO se lee de
    // la ventana en cada paso. Si se leyera, el mínimo de la app (que llega
    // tarde y desde el centro) la correría un poco cada vez, y esos poquitos
    // se sumaban hasta sacarla de la pantalla.
    //
    // El mínimo de la app no lo dice Hyprland, así que se APRENDE: antes de
    // pedir el tamaño nuevo, se compara la ventana con lo que se pidió en el
    // paso anterior. Si mide más, la app no aceptó y ese es su mínimo: desde
    // ahí no se le pide nada más chico. Sin esto, cada paso por debajo del
    // mínimo rebotaba (Hyprland la achicaba y la app la volvía a agrandar
    // desde el centro). Lo pedido se guarda en una tabla global de Lua,
    // `qs_resize`, por dirección: la de Hyprland dura entre un dispatch y
    // otro. `first` la empieza de cero en cada arrastre, y keepCorner la
    // borra al soltar.
    //
    // Y SIN ANIMACIÓN mientras dura el arrastre (la propiedad `no_anim` de
    // esa ventana): cada cambio de tamaño se anima con la curva de `windows`
    // de look_feel.lua (700 ms), así que con un paso por fotograma la ventana
    // iba siempre persiguiendo al arco, despegada de él. Es lo que hace
    // Hyprland con SUPER + clic derecho. keepCorner la devuelve al soltar.
    //
    // El movimiento es RELATIVO (cuánto falta para llegar a la esquina, en
    // las mismas coordenadas que w.at): así no importa si el `move` absoluto
    // de Hyprland cuenta desde el monitor o desde el escritorio entero.
    function resizeWindow(screen, address, box, growsRight, growsDown, first): void {
        if (!address || !screen || !box)
            return;

        const key = "qs_resize['" + address + "']";
        root.placeWindow(screen, address, box, growsRight, growsDown,
            (first ? " hl.dispatch(hl.dsp.window.set_prop({ prop = 'no_anim', value = '1', window = w }))" : "")
            + " qs_resize = qs_resize or {}"
            + " local s = " + (first ? "{}" : key + " or {}")
            // ¿La app no aceptó lo de la vez pasada? Ese es su mínimo.
            + " if s.w and w.size.x > s.w then s.minw = w.size.x end"
            + " if s.h and w.size.y > s.h then s.minh = w.size.y end"
            + " hl.dispatch(hl.dsp.window.resize({"
            + " x = math.max(" + Math.round(box.width) + ", s.minw or 0),"
            + " y = math.max(" + Math.round(box.height) + ", s.minh or 0),"
            + " relative = false, window = w }))"
            // Lo que quedó pedido, para compararlo en el siguiente paso.
            + " s.w, s.h = w.size.x, w.size.y " + key + " = s",
            "");
    }

    // Solo volver a poner la esquina contraria en su sitio, sin pedir tamaño.
    // Para después de soltar: el mínimo de la app puede llegar cuando ya no
    // viene otro paso del arrastre que lo corrija. Se olvida lo aprendido y
    // vuelve la animación: `unset` quita solo lo que puso la shell (si una
    // regla tuya ya le quitaba la animación a esa app, se respeta). Va
    // DESPUÉS de colocarla, para que esta última corrección tampoco se anime.
    function keepCorner(screen, address, box, growsRight, growsDown): void {
        if (!address || !screen || !box)
            return;
        root.placeWindow(screen, address, box, growsRight, growsDown,
            " if qs_resize then qs_resize['" + address + "'] = nil end",
            " hl.dispatch(hl.dsp.window.set_prop({ prop = 'no_anim', value = 'unset', window = w }))");
    }

    // `before` / `after`: el Lua que corre antes y después de colocar la
    // ventana, con ella ya en `w`.
    //
    // Ojo, dos cosas que Hyprland.dispatch (igual que hyprctl) no perdona:
    //   - todo en UNA línea: el mensaje se corta en el primer salto;
    //   - sin `return` dentro de la función: con él, Hyprland responde "ok"
    //     pero no hace nada. Por eso la guarda es un `if … then … end`.
    function placeWindow(screen, address, box, growsRight, growsDown, before, after): void {
        // La esquina que se queda, en coordenadas de todo el escritorio (las
        // de w.at), y cuánto le falta a la ventana real para llegar a ella.
        const cornerX = Math.round(screen.x + (growsRight ? box.x : box.x + box.width));
        const cornerY = Math.round(screen.y + (growsDown ? box.y : box.y + box.height));
        const dx = growsRight ? cornerX + " - w.at.x" : cornerX + " - w.size.x - w.at.x";
        const dy = growsDown ? cornerY + " - w.at.y" : cornerY + " - w.size.y - w.at.y";

        Hyprland.dispatch("function() local w = hl.get_window('address:0x" + address + "')"
            + " if w and w.floating then" + before
            + " local dx, dy = " + dx + ", " + dy
            + " if dx ~= 0 or dy ~= 0 then"
            + " hl.dispatch(hl.dsp.window.move({ x = dx, y = dy, relative = true, window = w }))"
            + " end" + after + " end end");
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