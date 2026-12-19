// CASO DE USO: el menú de la app activa (tocar su nombre en la barra), con
// las opciones del Monitor del sistema sobre su proceso: propiedades, mapas
// de memoria, archivos abiertos, prioridad, afinidad, pausar, reanudar,
// terminar y forzar detención.
//
// Reglas:
//   - El proceso es el dueño de la ventana (su PID, según Hyprland). En apps
//     de varios procesos (un navegador) es el principal, igual que en el
//     Monitor del sistema.
//   - Si ese proceso es tu propia shell (las ventanas de Quickshell, como
//     Ajustes), no se deja pausar ni cerrar: se congelaría la barra, con
//     todo y el menú para reanudarla.
//   - Subir la prioridad (un nice menor que el actual) pide contraseña
//     (pkexec): Linux no deja a un usuario normal subírsela ni a sus propios
//     procesos, ni regresarla a donde estaba. Bajarla no pide nada.
//   - La prioridad y los CPU se cambian en todos los hilos: si no, en un
//     navegador solo se notaría en el hilo principal.
//   - Las prioridades son las del Monitor del sistema: Muy alta -20, Alta -5,
//     Normal 0, Baja 5, Muy baja 19.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.hyprland
import qs.data.system

Singleton {
    id: root

    // ── A quién se le habla ──────────────────────────────────────────

    // El PID del proceso de la ventana (0 mientras se busca o si no hay).
    property int pid: 0
    // Buscando el PID con Hyprland.
    property bool looking: false

    // Empieza con la ventana de esa dirección (la activa del monitor).
    function openFor(address): void {
        root.pid = 0;
        root.looking = true;
        HyprlandRepository.windowPid(address, found => {
            root.looking = false;
            root.pid = found;
            if (found > 0)
                ProcessRepository.inspect(found);
        });
    }

    function refresh(): void {
        if (root.pid > 0)
            ProcessRepository.inspect(root.pid);
    }

    // Tras cambiar la prioridad o los CPU, se vuelve a leer.
    Connections {
        target: ProcessRepository

        function onChanged() {
            root.refresh();
        }
    }

    // ── Lo que se sabe de él ─────────────────────────────────────────

    readonly property var info: ProcessRepository.info

    // Lo leído es de ESTE proceso (no el de una apertura anterior).
    readonly property bool loaded: root.pid > 0 && Number(root.info.pid) === root.pid
    readonly property bool gone: root.loaded && root.info.gone === "1"
    readonly property bool ready: root.loaded && !root.gone
    readonly property bool notFound: !root.looking && root.pid === 0

    readonly property bool isShell: root.ready && Number(root.info.shellpid) === root.pid

    readonly property string procState: root.info.state ?? ""
    readonly property bool paused: root.procState === "T" || root.procState === "t"
    readonly property string stateLabel: ({
        R: "En ejecución",
        S: "En espera",
        D: "Esperando al disco",
        T: "Pausado",
        t: "Pausado",
        Z: "Zombi",
        I: "Inactivo"
    })[root.procState] ?? "—"

    readonly property string processName: root.info.name ?? ""
    readonly property string user: root.info.user ?? ""
    readonly property string command: root.info.cmd ?? ""
    readonly property string executable: root.info.exe ?? ""
    readonly property int threads: Number(root.info.Threads) || 0

    readonly property string memory: root.formatKb(Number(root.info.VmRSS))
    readonly property string virtualMemory: root.formatKb(Number(root.info.VmSize))
    readonly property string sharedMemory: root.formatKb(Number(root.info.RssFile || 0) + Number(root.info.RssShmem || 0))

    // CPU como en top: lo que gastó en medio segundo, 100 % = un núcleo.
    readonly property string cpu: {
        const before = Number(root.info.cputicks);
        const after = Number(root.info.cputicks2);
        const hz = Number(root.info.tck) || 100;
        if (!(after >= before))
            return "—";
        return ((after - before) / hz / 0.5 * 100).toFixed(1) + " %";
    }

    readonly property string cpuTime: root.formatSeconds(Number(root.info.cputicks2 || root.info.cputicks) / (Number(root.info.tck) || 100))

    readonly property string started: {
        const elapsed = Number(root.info.elapsed);
        if (!(elapsed >= 0) || root.info.elapsed === undefined)
            return "—";
        const when = new Date(Date.now() - elapsed * 1000);
        return when.toLocaleString(Qt.locale("es_MX"), "ddd d MMM, h:mm ap");
    }

    // ── Prioridad ────────────────────────────────────────────────────

    readonly property int nice: Number(root.info.nice) || 0

    readonly property var priorities: [
        { label: "Muy alta", nice: -20 },
        { label: "Alta", nice: -5 },
        { label: "Normal", nice: 0 },
        { label: "Baja", nice: 5 },
        { label: "Muy baja", nice: 19 }
    ]

    readonly property string priorityLabel: {
        const preset = root.priorities.find(p => p.nice === root.nice);
        return preset ? preset.label : "Personalizada (" + root.nice + ")";
    }

    // ¿Ponerle este nice pide contraseña?
    function needsPassword(nice): bool {
        return nice < root.nice;
    }

    function setPriority(nice): void {
        if (!root.ready || nice === root.nice)
            return;
        const tids = String(root.info.tids ?? "").trim().split(/\s+/).filter(t => t !== "");
        ProcessRepository.renice(tids.length > 0 ? tids : [String(root.pid)], nice, root.needsPassword(nice));
    }

    // ── Afinidad (en qué CPU puede correr) ───────────────────────────

    readonly property int cpuCount: Number(root.info.cpus) || 0

    // "0-3,6" → [0, 1, 2, 3, 6]
    readonly property var affinity: root.parseCpuList(root.info.affinity ?? "")

    function setAffinity(cpus): void {
        if (!root.ready || cpus.length === 0)
            return;
        ProcessRepository.setAffinity(root.pid, cpus.slice().sort((a, b) => a - b).join(","));
    }

    function parseCpuList(text): var {
        const out = [];
        for (const part of String(text).split(",")) {
            const range = part.trim().split("-").map(Number);
            if (range.length === 1 && !isNaN(range[0]) && part.trim() !== "")
                out.push(range[0]);
            else if (range.length === 2 && !isNaN(range[0]) && !isNaN(range[1]))
                for (let c = range[0]; c <= range[1]; ++c)
                    out.push(c);
        }
        return out;
    }

    // ── Pausar, reanudar, cerrar ─────────────────────────────────────

    readonly property bool canPause: root.ready && !root.isShell && !root.paused
    readonly property bool canResume: root.ready && root.paused
    readonly property bool canEnd: root.ready && !root.isShell

    function pause(): void {
        if (root.canPause)
            ProcessRepository.sendSignal(root.pid, "STOP");
    }

    function resume(): void {
        if (root.canResume)
            ProcessRepository.sendSignal(root.pid, "CONT");
    }

    // Le pide que se cierre (como cerrar la ventana a la fuerza, pero puede
    // guardar o despedirse).
    function terminate(): void {
        if (root.canEnd)
            ProcessRepository.sendSignal(root.pid, "TERM");
    }

    // Lo mata en el acto: no guarda nada. Uno pausado también muere.
    function forceStop(): void {
        if (root.canEnd)
            ProcessRepository.sendSignal(root.pid, "KILL");
    }

    // ── Mapas de memoria ─────────────────────────────────────────────

    function loadMaps(): void {
        if (root.ready)
            ProcessRepository.loadMaps(root.pid);
    }

    readonly property bool mapsLoading: ProcessRepository.mapsLoading
    readonly property var maps: ProcessRepository.mapsPid !== root.pid ? [] : ProcessRepository.maps.map(entry => {
        const path = entry[1];
        const anonymous = path === "[anon]";
        return {
            name: anonymous ? "Memoria anónima" : (path.startsWith("[") ? path : path.split("/").pop()),
            path: anonymous || path.startsWith("[") ? "" : path,
            size: root.formatKb(entry[0])
        };
    })

    // ── Archivos abiertos ────────────────────────────────────────────

    function loadFiles(): void {
        if (root.ready)
            ProcessRepository.loadFiles(root.pid);
    }

    readonly property bool filesLoading: ProcessRepository.filesLoading
    readonly property int filesTotal: ProcessRepository.filesPid === root.pid ? ProcessRepository.filesTotal : 0
    readonly property var files: ProcessRepository.filesPid !== root.pid ? [] : ProcessRepository.files.map(entry => {
        const target = entry[1];
        let kind = "Otro";
        let name = target;
        if (target.startsWith("/dev/")) {
            kind = "Dispositivo";
        } else if (target.startsWith("/")) {
            kind = "Archivo";
        } else if (target.startsWith("socket:")) {
            kind = "Socket";
        } else if (target.startsWith("pipe:")) {
            kind = "Tubería";
        } else if (target.startsWith("anon_inode:")) {
            kind = "Inodo anónimo";
            name = target.slice("anon_inode:".length).replace(/^\[|\]$/g, "");
        }
        return { fd: entry[0], kind: kind, name: name };
    })

    // ── Formato ──────────────────────────────────────────────────────

    // kB → "12.3 MB" (punto decimal, como "Acerca de").
    function formatKb(kb): string {
        if (!(kb > 0))
            return "—";
        if (kb >= 1048576)
            return (kb / 1048576).toFixed(1) + " GB";
        if (kb >= 1024)
            return (kb / 1024).toFixed(1) + " MB";
        return Math.round(kb) + " kB";
    }

    function formatSeconds(seconds): string {
        if (!(seconds >= 0))
            return "—";
        if (seconds < 60)
            return seconds.toFixed(1) + " s";
        const hours = Math.floor(seconds / 3600);
        const minutes = Math.floor((seconds % 3600) / 60);
        if (hours > 0)
            return hours + " h " + minutes + " min";
        return minutes + " min " + Math.floor(seconds % 60) + " s";
    }
}
