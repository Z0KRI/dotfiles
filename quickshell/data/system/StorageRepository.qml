pragma Singleton

// REPOSITORIO: el espacio en disco. Tres cosas, y ninguna decide nada (cómo
// se agrupa, qué colores y qué se recomienda es de domain/system/Storage):
//
//   1. LOS DISCOS (rápido): `df` con cada sistema de archivos montado de un
//      disco de verdad (/dev/…), con su etiqueta y el modelo del disco
//      (`lsblk`). Y en cuál vive tu carpeta personal.
//   2. EL DESGLOSE (lento): cuánto ocupa cada categoría (`du`). Recorre tu
//      carpeta personal entera, así que puede tardar de segundos a un par de
//      minutos la primera vez; corre con prioridad baja (nice + ionice) para
//      no estorbarte, y manda cada categoría en cuanto la tiene: la página se
//      va llenando sola, como en macOS ("Calculando…").
//      Los paquetes de Arch NO se recorren: su tamaño ya lo apunta pacman en
//      /var/lib/pacman/local/*/desc (%SIZE%), y sumarlo es instantáneo.
//   3. LIMPIAR: vaciar la papelera (`gio trash --empty`, la misma de Nautilus)
//      y quitar de la caché de pacman lo que ya no está instalado
//      (`pacman -Sc`, por pkexec: es de root).
//
// Las rutas: las carpetas de usuario salen de xdg-user-dir (Documentos,
// Imágenes…) y, por si acaso, también se prueban los nombres en inglés y en
// español. Una carpeta se cuenta una sola vez aunque aparezca dos veces (por
// un enlace, o porque xdg y el nombre fijo son la misma).

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    // [{ source, fstype, size, used, free, target, label, model, transport, removable }]
    property var volumes: []
    // El dispositivo donde vive tu carpeta personal (para saber si /home es
    // otra partición).
    property string homeSource: ""
    property bool volumesLoaded: false

    // { documents: 123, photos: 456, … } en bytes; se va llenando.
    property var sizes: ({})
    // { documents: "/home/tú/Documentos", … }: la primera carpeta que se
    // encontró de cada categoría, para abrirla en Nautilus.
    property var folders: ({})
    property int packages: 0
    property bool scanning: false
    property real scannedAt: 0          // hora unix del último desglose completo

    property string cleaning: ""        // "" | "trash" | "packages"
    property string lastError: ""

    signal cleaned(string what)

    // ── leer ─────────────────────────────────────────────────────
    function refreshVolumes(): void {
        if (!volumesProc.running)
            volumesProc.running = true;
    }

    function scan(): void {
        if (scanProc.running)
            return;
        root.sizes = ({});
        root.folders = ({});
        root.scanning = true;
        scanProc.running = true;
    }

    // ── limpiar ──────────────────────────────────────────────────
    function emptyTrash(): void {
        if (cleaner.running)
            return;
        root.cleaning = "trash";
        root.lastError = "";
        cleaner.command = ["sh", "-c", root.trashScript];
        cleaner.running = true;
    }

    // pacman -Sc: deja en la caché solo las versiones que tienes instaladas
    // (para poder reinstalarlas sin descargar) y quita las viejas y las de
    // paquetes que ya borraste. --noconfirm contesta lo de siempre (sí).
    function cleanPackageCache(): void {
        if (cleaner.running)
            return;
        root.cleaning = "packages";
        root.lastError = "";
        PolkitRepository.expect("Ajustes del Sistema", "limpiar la caché de paquetes de pacman");
        cleaner.command = ["pkexec", "pacman", "-Sc", "--noconfirm"];
        cleaner.running = true;
    }

    // ── internos ─────────────────────────────────────────────────

    // Una línea por sistema de archivos. `read` deja en `target` el resto de
    // la línea: un punto de montaje con espacios llega completo.
    readonly property string volumesScript: [
        "home=$(df -P -- \"$HOME\" 2>/dev/null | awk 'NR==2{print $1}')",
        "printf 'home\\t%s\\n' \"$home\"",
        "df -B1 --output=source,fstype,size,used,avail,target -x tmpfs -x devtmpfs -x efivarfs "
            + "-x overlay -x squashfs -x ramfs 2>/dev/null | tail -n +2 |",
        "while read -r src fs size used avail target; do",
        "  case \"$src\" in /dev/*) ;; *) continue ;; esac",
        "  label=$(lsblk -no LABEL -- \"$src\" 2>/dev/null | head -n1)",
        "  disk=$(lsblk -snPo TYPE,MODEL,TRAN,RM -- \"$src\" 2>/dev/null | grep 'TYPE=\"disk\"' | head -n1)",
        "  printf 'vol\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' \"$src\" \"$fs\" \"$size\" \"$used\" \"$avail\" \"$target\" \"$label\" \"$disk\"",
        "done",
        "exit 0"
    ].join("\n")

    // Cada categoría sale en una línea: cat <clave> <bytes> <primera carpeta>.
    // `sum` deja el resultado en T y FIRST (sin subshell: así `seen` recuerda
    // de una categoría a la otra y nada se cuenta dos veces).
    readonly property string scanScript: [
        "set -u",
        "H=$HOME",
        "homereal=$(readlink -f -- \"$H\")",
        "seen='|'",
        "slow() { if command -v ionice >/dev/null 2>&1; then nice -n 19 ionice -c 3 \"$@\"; else nice -n 19 \"$@\"; fi; }",
        "xdg() { command -v xdg-user-dir >/dev/null 2>&1 && xdg-user-dir \"$1\" 2>/dev/null; }",
        // Nunca tu carpeta personal entera: xdg-user-dir la da cuando no hay
        // carpeta de ese tipo.
        "sum() {",
        "  T=0; FIRST=''",
        "  for p in \"$@\"; do",
        "    [ -n \"$p\" ] && [ -e \"$p\" ] || continue",
        "    r=$(readlink -f -- \"$p\") || continue",
        "    [ \"$r\" = \"$homereal\" ] && continue",
        "    case \"$seen\" in *\"|$r|\"*) continue ;; esac",
        "    seen=\"$seen$r|\"",
        "    [ -z \"$FIRST\" ] && FIRST=$p",
        "    s=$(slow du -sbxH -- \"$p\" 2>/dev/null | cut -f1)",
        "    T=$((T + ${s:-0}))",
        "  done",
        "}",
        "category() { key=$1; shift; sum \"$@\"; printf 'cat\\t%s\\t%s\\t%s\\n' \"$key\" \"$T\" \"$FIRST\"; }",
        // Lo instantáneo primero.
        "awk '/^%SIZE%$/{getline; s+=$1; n++} END{printf \"cat\\tarch\\t%.0f\\t\\npkgs\\t%d\\n\", s, n}' "
            + "/var/lib/pacman/local/*/desc 2>/dev/null",
        "category packages /var/cache/pacman/pkg",
        // De la caché de pacman, lo que `pacman -Sc` quitaría: versiones que
        // ya no son las instaladas (linux-6.1-1-x86_64.pkg.tar.zst sin
        // "linux 6.1-1" en pacman -Q).
        "old=$( { pacman -Q 2>/dev/null | awk '{print \"I\\t\" $1 \"-\" $2}'; "
            + "find /var/cache/pacman/pkg -maxdepth 1 -type f -name '*.pkg.tar.*' ! -name '*.sig' -printf 'F\\t%f\\t%s\\n' 2>/dev/null; } "
            + "| awk -F'\\t' '$1==\"I\"{i[$2]=1; next} $1==\"F\"{n=$2; sub(/-[^-]+\\.pkg\\.tar\\..*$/, \"\", n); if (!(n in i)) s+=$3} END{printf \"%.0f\\n\", s}')",
        "printf 'cat\\tpackages_old\\t%s\\t\\n' \"${old:-0}\"",
        "category trash \"$H/.local/share/Trash\"",
        "category documents \"$(xdg DOCUMENTS)\" \"$H/Documents\" \"$H/Documentos\" \"$(xdg DESKTOP)\" \"$H/Desktop\" "
            + "\"$H/Escritorio\" \"$(xdg DOWNLOAD)\" \"$H/Downloads\" \"$H/Descargas\"",
        "category photos \"$(xdg PICTURES)\" \"$H/Pictures\" \"$H/Imágenes\"",
        "category music \"$(xdg MUSIC)\" \"$H/Music\" \"$H/Música\"",
        "category videos \"$(xdg VIDEOS)\" \"$H/Videos\" \"$H/Vídeos\"",
        "category games \"$H/.local/share/Steam\" \"$H/Games\" \"$H/.local/share/lutris\" "
            + "\"$H/.local/share/bottles\" \"$H/.var/app/com.valvesoftware.Steam\" \"$H/.config/heroic\"",
        "category developer \"$H/.cargo\" \"$H/.rustup\" \"$H/.npm\" \"$H/.bun\" \"$H/.nvm\" \"$H/.pyenv\" "
            + "\"$H/.conda\" \"$H/miniconda3\" \"$H/anaconda3\" \"$H/.gradle\" \"$H/.m2\" \"$H/go\" "
            + "\"$H/.local/share/containers\" \"$H/.android\" \"$H/Android\" \"$H/.dotnet\" \"$H/.nuget\" "
            + "\"$H/.vscode\" \"$H/.local/share/JetBrains\"",
        "category apps_home \"$H/.local/share/flatpak\" \"$H/Applications\" \"$H/AppImages\"",
        "category apps_system /var/lib/flatpak /var/lib/snapd/snaps",
        "category cache \"$H/.cache\"",
        // Lo más lento al final: toda tu carpeta. Lo que no cayó en ninguna
        // categoría es "Otros archivos" (lo calcula el dominio).
        "home=$(slow du -sbx -- \"$H\" 2>/dev/null | cut -f1)",
        "printf 'cat\\thome\\t%s\\t%s\\n' \"${home:-0}\" \"$H\"",
        "exit 0"
    ].join("\n")

    // gio vacía la papelera de Nautilus (y la de otros discos). Sin gvfs
    // corriendo, gio puede "terminar bien" sin borrar nada: por eso después
    // se borra a mano lo que haya quedado en la de tu carpeta.
    readonly property string trashScript: [
        "command -v gio >/dev/null 2>&1 && gio trash --empty 2>/dev/null",
        "T=\"${XDG_DATA_HOME:-$HOME/.local/share}/Trash\"",
        "for d in \"$T/files\" \"$T/info\" \"$T/expunged\"; do",
        "  [ -d \"$d\" ] && find \"$d\" -mindepth 1 -delete",
        "done",
        "exit 0"
    ].join("\n")

    // lsblk -P: TYPE="disk" MODEL="Samsung SSD 980 1TB" TRAN="nvme" RM="0"
    function pairs(text) {
        const out = {};
        const re = /([A-Z]+)="([^"]*)"/g;
        let match;
        while ((match = re.exec(text)) !== null)
            out[match[1]] = match[2].replace(/\\x([0-9a-fA-F]{2})/g,
                                             (_, hex) => String.fromCharCode(parseInt(hex, 16))).trim();
        return out;
    }

    function parseVolumes(text): void {
        const list = [];
        const seen = {};
        for (const line of text.split("\n")) {
            const parts = line.split("\t");
            if (parts[0] === "home") {
                root.homeSource = parts[1] ?? "";
                continue;
            }
            if (parts[0] !== "vol" || parts.length < 9)
                continue;

            // btrfs: / y /home son el mismo sistema de archivos (subvolúmenes);
            // se queda el primero, que es el de más arriba.
            const source = parts[1];
            if (seen[source])
                continue;
            seen[source] = true;

            const size = Number(parts[3]) || 0;
            const free = Number(parts[5]) || 0;
            const disk = root.pairs(parts[8]);
            list.push({
                source: source,
                fstype: parts[2],
                size: size,
                // Lo reservado para root cuenta como ocupado: así ocupado +
                // disponible = capacidad, como lo enseña macOS.
                used: Math.max(0, size - free),
                free: free,
                target: parts[6].trim(),
                label: parts[7],
                model: disk.MODEL ?? "",
                transport: disk.TRAN ?? "",
                removable: disk.RM === "1"
            });
        }
        root.volumes = list;
        root.volumesLoaded = true;
    }

    function parseScanLine(line): void {
        const parts = line.split("\t");
        if (parts[0] === "cat" && parts.length >= 3) {
            const next = Object.assign({}, root.sizes);
            next[parts[1]] = Number(parts[2]) || 0;
            root.sizes = next;
            if (parts[3]) {
                const folders = Object.assign({}, root.folders);
                folders[parts[1]] = parts[3];
                root.folders = folders;
            }
        } else if (parts[0] === "pkgs") {
            root.packages = Number(parts[1]) || 0;
        }
    }

    Process {
        id: volumesProc

        command: ["sh", "-c", root.volumesScript]
        stdout: StdioCollector {
            id: volumesOut

            onStreamFinished: root.parseVolumes(volumesOut.text)
        }
    }

    Process {
        id: scanProc

        command: ["sh", "-c", root.scanScript]
        stdout: SplitParser {
            onRead: data => root.parseScanLine(data)
        }
        onExited: {
            root.scanning = false;
            root.scannedAt = Date.now() / 1000;
        }
    }

    Process {
        id: cleaner

        stderr: StdioCollector {
            id: cleanerErr
        }
        onExited: code => {
            const what = root.cleaning;
            root.cleaning = "";
            // 126/127: cancelaste la contraseña de pkexec.
            if (code !== 0)
                root.lastError = code === 126 || code === 127
                    ? "Se canceló."
                    : (cleanerErr.text.trim().split("\n").pop() || "No se pudo limpiar.");
            root.cleaned(what);
        }
    }
}
