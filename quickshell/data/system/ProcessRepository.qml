// REPOSITORIO: un proceso del sistema, por su PID. Lo que hace el Monitor del
// sistema con el proceso que eliges:
//
//   - inspect(pid)    lee /proc y deja `info` (clave → texto, en crudo).
//   - loadMaps(pid)   la memoria que usa cada archivo mapeado (/proc/PID/smaps).
//   - loadFiles(pid)  sus descriptores abiertos (/proc/PID/fd).
//   - sendSignal      pausar (STOP), reanudar (CONT), terminar (TERM), matar (KILL).
//   - renice          cambia la prioridad; con asRoot, por pkexec.
//   - setAffinity     los CPU donde puede correr (taskset).
//
// Todo en crudo: qué se permite y cómo se muestra son reglas y viven en
// domain/system/AppProcess.
//
// ¿Por qué scripts y no FileView? Los archivos de /proc dicen medir 0 bytes
// (el kernel los genera al leerlos) y varios datos no son archivos (ps,
// taskset). Un proceso corto junta todo de una vez.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    // ── Datos del proceso ─────────────────────────────────────────────

    // clave → texto del último inspect. Claves: pid, shellpid (el PID de tu
    // shell: el padre del script), gone, name, user, state, nice, cputicks,
    // cputicks2 (medio segundo después), tck, VmRSS, VmSize, RssFile,
    // RssShmem, Threads (kB los de memoria), elapsed (segundos vivo), cmd,
    // exe, cpus, affinity ("0-3,6"), tids (los hilos, separados por espacio).
    property var info: ({})
    readonly property bool inspecting: probe ? probe.running : false

    // [[kB, ruta], …] de mayor a menor.
    property var maps: []
    property int mapsPid: 0
    readonly property bool mapsLoading: mapsProbe ? mapsProbe.running : false

    // [[fd, destino], …] y cuántos tiene en total (la lista se corta en 300).
    property var files: []
    property int filesTotal: 0
    property int filesPid: 0
    readonly property bool filesLoading: filesProbe ? filesProbe.running : false

    // Terminó un cambio (prioridad o afinidad), salga bien o no (pkexec
    // cancelado): quien escuche vuelve a leer el proceso.
    signal changed()

    // El último PID pedido. Si llega otra petición mientras corre el script,
    // al terminar se descarta lo leído y se vuelve a correr con este.
    property int wantedPid: 0

    function inspect(pid): void {
        root.wantedPid = pid;
        if (!probe.running)
            root.startProbe();
    }

    function startProbe(): void {
        probe.collected = ({});
        probe.pid = root.wantedPid;
        probe.command = ["sh", "-c", root.probeScript, "sh", String(root.wantedPid)];
        probe.running = true;
    }

    function loadMaps(pid): void {
        if (mapsProbe.running)
            return;
        root.maps = [];
        root.mapsPid = pid;
        mapsProbe.collected = [];
        mapsProbe.command = ["sh", "-c", root.mapsScript, "sh", String(pid)];
        mapsProbe.running = true;
    }

    function loadFiles(pid): void {
        if (filesProbe.running)
            return;
        root.files = [];
        root.filesTotal = 0;
        root.filesPid = pid;
        filesProbe.collected = [];
        filesProbe.command = ["sh", "-c", root.filesScript, "sh", String(pid)];
        filesProbe.running = true;
    }

    // ── Acciones ──────────────────────────────────────────────────────

    // sig: "STOP", "CONT", "TERM" o "KILL".
    function sendSignal(pid, sig): void {
        Quickshell.execDetached(["kill", "-" + sig, String(pid)]);
    }

    // tids: los hilos (renice -p a cada uno: sobre el PID solo cambiaría el
    // hilo principal).
    function renice(tids, nice, asRoot): void {
        const command = ["renice", "-n", String(nice), "-p"].concat(tids.map(String));
        if (asRoot)
            PolkitRepository.expect("Monitor del sistema", "cambiar la prioridad de un proceso de otro usuario");
        root.runChange(asRoot ? ["pkexec"].concat(command) : command);
    }

    // list: "0,2,3". -a: en todos los hilos.
    function setAffinity(pid, list): void {
        root.runChange(["taskset", "-a", "-pc", list, String(pid)]);
    }

    function runChange(command): void {
        if (change.running)
            return;
        change.command = command;
        change.running = true;
    }

    Process {
        id: change

        onExited: (exitCode, exitStatus) => root.changed()
    }

    // ── Los scripts ───────────────────────────────────────────────────

    // Los campos de /proc/PID/stat se cuentan DESPUÉS del ")" del nombre
    // (el nombre puede traer espacios): ahí $1 es el campo 3 (estado), así
    // que el campo N es ${N-2}. utime 14 y stime 15 → ${12} y ${13};
    // nice 19 → ${17}.
    readonly property string probeScript: [
        'p=$1',
        'echo "pid=$p"',
        'echo "shellpid=$PPID"',
        '[ -r /proc/$p/stat ] || { echo "gone=1"; exit 0; }',
        'echo "name=$(cat /proc/$p/comm)"',
        'echo "user=$(stat -c %U /proc/$p)"',
        's=$(cat /proc/$p/stat); r=${s##*) }; set -- $r',
        'echo "state=$1"',
        'echo "nice=${17}"',
        'echo "cputicks=$((${12} + ${13}))"',
        'echo "tck=$(getconf CLK_TCK)"',
        "grep -E '^(VmRSS|VmSize|RssFile|RssShmem|Threads):' /proc/$p/status | tr -d ' \\t' | sed 's/:/=/; s/kB$//'",
        "echo \"elapsed=$(ps -o etimes= -p $p | tr -d ' ')\"",
        "echo \"cmd=$(tr '\\0\\t\\n' '   ' < /proc/$p/cmdline)\"",
        'echo "exe=$(readlink /proc/$p/exe)"',
        'echo "cpus=$(nproc --all)"',
        'a=$(taskset -pc $p 2>/dev/null); echo "affinity=${a##*: }"',
        "echo \"tids=$(ls /proc/$p/task | tr '\\n' ' ')\"",
        // La CPU se mide como top: lo que gastó en medio segundo.
        'sleep 0.5',
        's=$(cat /proc/$p/stat 2>/dev/null) && { r=${s##*) }; set -- $r; echo "cputicks2=$((${12} + ${13}))"; }'
    ].join("\n")

    // Suma el Rss de cada mapeo por archivo (los anónimos juntos).
    readonly property string mapsScript: [
        "awk '/^[0-9a-f]+-[0-9a-f]+ /{f=\"\"; for(i=6;i<=NF;i++) f=f (i>6?\" \":\"\") $i; if(f==\"\") f=\"[anon]\"; next}",
        "     /^Rss:/{r[f]+=$2}",
        "     END{for(k in r) if(r[k]>0) printf \"%d\\t%s\\n\", r[k], k}' /proc/$1/smaps 2>/dev/null | sort -rn | head -n 80"
    ].join("\n")

    readonly property string filesScript: [
        'p=$1',
        'echo "total\t$(ls /proc/$p/fd 2>/dev/null | wc -l)"',
        'for f in /proc/$p/fd/*; do t=$(readlink "$f") || continue; printf \'%s\\t%s\\n\' "${f##*/}" "$t"; done | sort -n | head -n 300'
    ].join("\n")

    // ── Los procesos ──────────────────────────────────────────────────

    Process {
        id: probe

        property int pid: 0
        property var collected: ({})

        stdout: SplitParser {
            onRead: line => {
                const at = line.indexOf("=");
                if (at > 0)
                    probe.collected[line.slice(0, at)] = line.slice(at + 1).trim();
            }
        }

        // Se publica todo junto: así el menú no parpadea llenándose renglón
        // por renglón. Si mientras tanto se pidió otro PID, se descarta.
        onExited: (exitCode, exitStatus) => {
            if (probe.pid === root.wantedPid)
                root.info = probe.collected;
            else
                root.startProbe();
        }
    }

    Process {
        id: mapsProbe

        property var collected: []

        stdout: SplitParser {
            onRead: line => {
                const tab = line.indexOf("\t");
                if (tab > 0)
                    mapsProbe.collected.push([Number(line.slice(0, tab)), line.slice(tab + 1)]);
            }
        }

        onExited: (exitCode, exitStatus) => root.maps = mapsProbe.collected
    }

    Process {
        id: filesProbe

        property var collected: []

        stdout: SplitParser {
            onRead: line => {
                const tab = line.indexOf("\t");
                if (tab <= 0)
                    return;
                const key = line.slice(0, tab);
                const value = line.slice(tab + 1);
                if (key === "total")
                    root.filesTotal = Number(value) || 0;
                else
                    filesProbe.collected.push([Number(key), value]);
            }
        }

        onExited: (exitCode, exitStatus) => root.files = filesProbe.collected
    }
}
