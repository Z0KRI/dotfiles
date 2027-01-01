pragma Singleton

// pragma Singleton va en la PRIMERA línea a propósito: el escáner de
// Quickshell solo lo busca en la cabecera, y la cabecera termina en la
// primera línea que tenga una llave, aunque sea un comentario.
//
// REPOSITORIO: el historial del portapapeles. Junta dos fuentes:
//
//   1. cliphist, que guarda LO QUE copiaste. `cliphist list` devuelve una
//      línea por entrada, "ID<TAB>vista previa", de la más nueva a la más
//      vieja. Esa línea completa es justo lo que esperan `cliphist decode` y
//      `cliphist delete`, así que se guarda tal cual en `line` y nunca hay
//      que reconstruirla.
//
//   2. meta.tsv, que escribe nuestro vigilante (store.sh, en esta misma
//      carpeta) cada vez que copias: CUÁNDO y DESDE QUÉ APP. cliphist 0.7 no
//      lo guarda (la versión que viene en camino sí, pero aún no sale). Las
//      dos se cruzan por el id de cliphist.
//
// El vigilante lo arranca Hyprland (hyprland.lua):
//     wl-paste --watch sh ~/.config/quickshell/data/clipboard/store.sh
//
// Qué se muestra, cómo se filtra y con qué atajo se pega lo decide
// domain/clipboard/SearchClipboard. Aquí solo se lee y se ejecuta.
//
// Las imágenes: cliphist solo da su descripción ("[[ binary data … png ]]").
// Para la miniatura se decodifican a archivos en $XDG_RUNTIME_DIR/z0-clipboard/
// (un tmpfs que se borra al cerrar sesión), una vez cada una, y `thumbs` dice
// dónde quedó cada una. Esos mismos archivos sirven para abrir o compartir.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // [{ id: "42", preview: "texto…", line: "42\ttexto…" }]
    property var entries: []

    // id → { time: segundos unix, app: "zen", type: "text/plain" }. Solo de
    // lo que se copió con el vigilante nuevo: lo de antes no tiene.
    property var meta: ({})

    // id → "file:///…/42.png", solo de las imágenes ya decodificadas.
    property var thumbs: ({})

    // Cuántas miniaturas se preparan, de las más nuevas: más atrás casi
    // nunca se ven y cada una es un archivo.
    readonly property int thumbLimit: 40
    property bool loaded: false
    // false si cliphist no está instalado.
    property bool available: true

    // Historial en pausa (Ajustes): el vigilante sigue, pero no guarda.
    property bool paused: false

    // El navegador predeterminado, por su id de .desktop sin ".desktop"
    // ("zen", "firefox"). Para la insignia de los enlaces.
    property string browserId: ""

    // Donde viven meta.tsv, `paused` y `carry`. La misma que usa store.sh.
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
                                       + "/z0-clipboard"

    // Copiaste algo (el vigilante escribió en meta.tsv). Quien tenga el
    // panel abierto puede volver a leer para que aparezca arriba al momento.
    signal stored()

    function refresh(): void {
        if (lister.running)
            lister.rerun = true;
        else
            lister.running = true;
    }

    // ── copiar y pegar ────────────────────────────────────────────
    //
    // Las dos dejan en `carry` la app de la que vino la entrada ANTES de
    // copiar. Copiar dispara al vigilante, y sin esto apuntaría como origen
    // la ventana activa (a donde vas a pegar), no la app original.

    // Lo deja en el portapapeles, nada más.
    function copy(line, app): void {
        if (!line)
            return;

        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$3" && printf "%s" "$2" > "$3/carry"\n'
            + 'printf "%s\\n" "$1" | cliphist decode | wl-copy',
            "sh", line, app || "", root.stateDir]);
    }

    // Lo copia y lo pega en la ventana activa con `mods` + V.
    //
    // El pegado tiene que esperar a que el panel se cierre: mientras está
    // abierto, el teclado es suyo. Quien llama lo cierra y esto espera un
    // poco antes de mandar la tecla. Además va con window = 'activewindow',
    // así Hyprland manda el atajo a esa ventana aunque el foco aún no haya
    // vuelto del todo.
    //
    // Con la config en Lua, `hyprctl dispatch` recibe la llamada de Lua
    // entera (así lo prueban los tests del propio Hyprland).
    function paste(line, mods, app): void {
        if (!line)
            return;

        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$4" && printf "%s" "$3" > "$4/carry"\n'
            + 'printf "%s\\n" "$1" | cliphist decode | wl-copy >/dev/null 2>&1\n'
            + 'sleep 0.15\n'
            + "hyprctl dispatch \"hl.dsp.send_shortcut({ mods = '$2', key = 'V', window = 'activewindow' })\" >/dev/null",
            "sh", line, mods || "CTRL", app || "", root.stateDir]);
    }

    // ── borrar ────────────────────────────────────────────────────

    // Todo el historial, sus miniaturas y sus datos.
    function wipe(): void {
        root.entries = [];
        lister.last = "\u0000";   // lo que diga cliphist después manda
        root.thumbs = ({});
        root.meta = ({});

        Quickshell.execDetached(["sh", "-c",
            'cliphist wipe; rm -rf "${XDG_RUNTIME_DIR:-/tmp}/z0-clipboard"; : > "$1/meta.tsv"',
            "sh", root.stateDir]);
    }

    function remove(line): void {
        root.removeMany([line]);
    }

    // Varias de una vez (las que ya caducaron): un solo `cliphist delete`,
    // que acepta una línea por entrada.
    function removeMany(lines): void {
        const gone = lines.filter(line => !!line);
        if (gone.length === 0)
            return;

        // Se quitan de la lista ya, sin esperar a cliphist: si no, la fila
        // tardaría un instante en desaparecer.
        root.entries = root.entries.filter(entry => gone.indexOf(entry.line) < 0);
        lister.last = "\u0000";   // lo que diga cliphist después manda

        Quickshell.execDetached(["sh", "-c",
            'printf "%s\\n" "$@" | cliphist delete', "sh"].concat(gone));
    }

    // ── pausa ─────────────────────────────────────────────────────
    //
    // Un archivo vacío que store.sh revisa en cada copia. Es un archivo y no
    // una preferencia de la shell porque el vigilante es un script de sh: no
    // puede preguntarle a Quickshell, pero sí ver si algo existe.
    function setPaused(on): void {
        root.paused = on;
        Quickshell.execDetached(["sh", "-c",
            on ? 'mkdir -p "$1" && : > "$1/paused"' : 'rm -f "$1/paused"',
            "sh", root.stateDir]);
    }

    // ── imágenes como archivo ─────────────────────────────────────
    //
    // Para abrirla o compartirla hace falta un archivo de verdad. Si ya tiene
    // miniatura, ese es; si no, se decodifica ahora y `done(ruta)` llega
    // cuando esté (o nunca, si falló).
    function imageFile(entry, extension, done): void {
        const known = root.thumbs[entry.id];
        if (known) {
            done(known.slice("file://".length));
            return;
        }

        exporter.done = done;
        exporter.command = ["sh", "-c",
            'dir="${XDG_RUNTIME_DIR:-/tmp}/z0-clipboard"\n'
            + 'mkdir -p "$dir" || exit 1\n'
            + 'file="$dir/$2.$3"\n'
            + '[ -s "$file" ] || printf "%s\\n" "$1" | cliphist decode > "$file" || exit 1\n'
            + 'printf "%s" "$file"',
            "sh", entry.line, entry.id, extension];
        exporter.running = true;
    }

    // ── lectura ───────────────────────────────────────────────────

    function parse(text) {
        return String(text || "").split("\n")
            .filter(line => line.length > 0)
            .map(line => {
                const tab = line.indexOf("\t");
                return {
                    id: tab >= 0 ? line.slice(0, tab) : line,
                    preview: tab >= 0 ? line.slice(tab + 1) : "",
                    line: line
                };
            });
    }

    // "812<TAB>1766246820<TAB>zen<TAB>text/plain" por línea → { "812": {…} }.
    // Si un id sale dos veces, gana la última línea.
    function parseMeta(text) {
        const next = {};
        String(text || "").split("\n").forEach(row => {
            const cells = row.split("\t");
            if (cells.length < 2 || cells[0] === "")
                return;
            next[cells[0]] = {
                time: Number(cells[1]) || 0,
                app: cells[2] ?? "",
                type: cells[3] ?? ""
            };
        });
        return next;
    }

    Process {
        id: lister

        property bool rerun: false
        // La última lista, tal como la dio cliphist.
        property string last: ""

        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 || exit 127; cliphist list"]

        stdout: StdioCollector {
            id: listed
        }

        onExited: (exitCode, exitStatus) => {
            root.available = exitCode !== 127;
            // Solo si cambió: el panel relee el historial cada vez que se
            // abre, y asignar otra lista igual le hacía destruir y crear de
            // nuevo todas sus filas a media animación.
            const text = root.available ? String(listed.text || "") : "";
            if (text !== lister.last || !root.loaded) {
                lister.last = text;
                root.entries = root.parse(text);
            }
            root.loaded = true;

            if (lister.rerun) {
                lister.rerun = false;
                lister.running = true;
                return;
            }

            root.makeThumbs();
        }
    }

    // Al arrancar: la carpeta tiene que existir ANTES de vigilar meta.tsv
    // (FileView vigila el archivo y su carpeta, pero no una carpeta que aún
    // no existe). De paso se pregunta si está en pausa y cuál es el
    // navegador.
    Process {
        id: setup

        running: true
        command: ["sh", "-c",
            'mkdir -p "$1" && touch "$1/meta.tsv"\n'
            + '[ -e "$1/paused" ] && echo paused\n'
            + 'echo "browser=$(xdg-mime query default x-scheme-handler/https 2>/dev/null)"',
            "sh", root.stateDir]

        stdout: StdioCollector {
            id: setupOut
        }

        onExited: (exitCode, exitStatus) => {
            const text = String(setupOut.text || "");
            root.paused = /^paused$/m.test(text);
            const browser = /^browser=(.*)$/m.exec(text);
            root.browserId = browser ? browser[1].trim().replace(/\.desktop$/, "") : "";
            metaFile.path = root.stateDir + "/meta.tsv";
        }
    }

    FileView {
        id: metaFile

        // Vacío hasta que `setup` crea la carpeta.
        path: ""
        watchChanges: true
        printErrors: false

        onLoaded: root.meta = root.parseMeta(metaFile.text())

        // El vigilante agregó una línea: copiaste algo.
        onFileChanged: {
            metaFile.reload();
            root.stored();
        }
    }

    Process {
        id: exporter

        property var done: null

        stdout: StdioCollector {
            id: exported
        }

        onExited: (exitCode, exitStatus) => {
            const path = String(exported.text || "").trim();
            if (exitCode === 0 && path !== "" && exporter.done)
                exporter.done(path);
            exporter.done = null;
        }
    }

    // ── miniaturas ────────────────────────────────────────────────
    //
    // Un solo proceso para todas: recibe las líneas de las imágenes y por
    // cada una escribe su archivo si todavía no existe. Imprime "id<TAB>ruta"
    // de las que quedaron, y de eso sale `thumbs`. La extensión es la que
    // dice cliphist (png, jpeg…), para que Qt sepa leerla.
    function makeThumbs(): void {
        const images = root.entries
            .filter(entry => /^\[\[ binary data .+ [a-z0-9]+ \d+x\d+ \]\]$/i.test(entry.preview))
            .slice(0, root.thumbLimit);

        if (images.length === 0 || thumbnailer.running)
            return;

        thumbnailer.command = ["sh", "-c",
            'dir="${XDG_RUNTIME_DIR:-/tmp}/z0-clipboard"\n'
            + 'mkdir -p "$dir" || exit 0\n'
            + 'for line in "$@"; do\n'
            + '  id="${line%%\t*}"\n'
            + '  ext=$(printf "%s" "$line" | sed -E "s/.* ([a-z0-9]+) [0-9]+x[0-9]+ \\]\\]$/\\1/I")\n'
            + '  file="$dir/$id.$ext"\n'
            + '  [ -s "$file" ] || printf "%s\\n" "$line" | cliphist decode > "$file" 2>/dev/null\n'
            + '  if [ -s "$file" ]; then printf "%s\\t%s\\n" "$id" "$file"; else rm -f "$file"; fi\n'
            + '  keep="$keep $id "\n'
            + 'done\n'
            // Las que ya no están entre las que se enseñan se borran: la
            // carpeta vive en la RAM y nadie más las quitaba. Con 10 minutos
            // de margen, por si acabas de abrir o compartir una vieja.
            + 'for old in $(find "$dir" -maxdepth 1 -type f -mmin +10 2>/dev/null); do\n'
            + '  name="${old##*/}"\n'
            + '  case "$keep" in *" ${name%%.*} "*) ;; *) rm -f "$old" ;; esac\n'
            + 'done',
            "sh"].concat(images.map(entry => entry.line));
        thumbnailer.running = true;
    }

    Process {
        id: thumbnailer

        stdout: StdioCollector {
            id: made
        }

        onExited: (exitCode, exitStatus) => {
            const next = {};
            String(made.text || "").split("\n").forEach(row => {
                const tab = row.indexOf("\t");
                if (tab > 0)
                    next[row.slice(0, tab)] = "file://" + row.slice(tab + 1);
            });
            // Solo si cambió (ver lister).
            if (JSON.stringify(next) !== JSON.stringify(root.thumbs))
                root.thumbs = next;
        }
    }
}
