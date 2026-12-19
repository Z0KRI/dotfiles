pragma Singleton

// REPOSITORIO: el idioma y la región del SISTEMA (las variables LANG,
// LANGUAGE y LC_* que leen todas las apps al abrirse). Nada de esto decide:
// qué se pone en cada variable es de domain/system/LanguageRegion.
//
//   1. LEER: /etc/locale.conf (lo escribe `localectl`) y, si existe,
//      ~/.config/locale.conf, que en Arch manda sobre el del sistema para tu
//      usuario (/etc/profile.d/locale.sh). Y qué idiomas están GENERADOS
//      (`localectl list-locales`): solo esos se pueden usar.
//   2. CAMBIAR:
//      - Si todo lo que se pide ya está generado: `localectl set-locale`.
//        Lo autoriza polkit (tu agente pide la contraseña y la recuerda unos
//        minutos).
//      - Si falta generar alguno: por pkexec, en UNA sola llamada, se
//        descomenta en /etc/locale.gen, se corre `locale-gen` y luego
//        `localectl set-locale`. Los valores van como argumentos, nunca
//        pegados al script, y se revisan otra vez adentro.
//      - Si usas ~/.config/locale.conf, se escribe ese (sin contraseña, salvo
//        para generar).
//
// Los nombres ("Español (México)", "Inglés (Estados Unidos)", "México")
// vienen de locales.json, junto a este archivo; lo genera names.py con los
// datos de CLDR.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string userPath: root.home + "/.config/locale.conf"
    property string systemPath: "/etc/locale.conf"
    // Los idiomas de respaldo (LANGUAGE) van aquí y no en /etc/locale.conf:
    // systemd-localed no acepta una lista ("es_MX:es:en_US:en is not
    // valid"). hosts/init.lua lo carga; vale para las apps que abras desde
    // ya (hyprctl eval), sin cerrar sesión. No va a git (es de esta máquina).
    readonly property string hyprPath: (Quickshell.env("XDG_CONFIG_HOME") || (root.home + "/.config"))
                                       + "/hypr/hosts/locale.lua"
    property var hypr: ({})             // { LANGUAGE: "es_MX:es:en_US:en" }

    property var system: ({})          // { LANG: "es_MX.UTF-8", … }
    property var user: ({})            // lo de ~/.config/locale.conf
    property bool hasUserFile: false
    property bool loaded: false

    // ["es_MX", "en_US", …]: los que ya se pueden usar.
    property var generated: []

    // { "es_MX": ["Español (México)", "Español (México)", "México"], … }
    property var names: ({})

    // Lo que cada app ve HOY (lo que había al iniciar sesión).
    readonly property var running: ({
        LANG: Quickshell.env("LANG") ?? "",
        LANGUAGE: Quickshell.env("LANGUAGE") ?? "",
        LC_TIME: Quickshell.env("LC_TIME") ?? ""
    })

    // Lo que valdrá en la próxima sesión. Mientras se aplica un cambio, ya
    // se enseña el cambio (si falla, regresa solo).
    property var pending: null
    readonly property var effective: root.pending ?? Object.assign({}, root.system, root.user, root.hypr)

    property bool applying: false
    property string lastError: ""

    // ── leer ─────────────────────────────────────────────────────
    function refresh(): void {
        if (reader.running)
            root.readAgain = true;     // lo de ahora puede ser de antes del cambio
        else
            reader.running = true;
        if (!lister.running)
            lister.running = true;
    }

    // ── cambiar ──────────────────────────────────────────────────
    //
    // values: { LANG: "es_MX.UTF-8", LANGUAGE: "es_MX:es:en_US:en", LC_TIME: … }
    // Lo que no venga se quita (como hace localectl).
    function apply(values): void {
        // Uno a la vez: si llega otro cambio mientras tanto (subir dos veces
        // seguidas), se aplica al terminar, el último que llegó.
        if (root.applying) {
            root.queued = values;
            root.pending = values;
            return;
        }

        const language = String(values.LANGUAGE ?? "");
        const pairs = Object.keys(values)
            .filter(key => /^(LANG|LC_[A-Z]+)$/.test(key) && values[key])
            .map(key => key + "=" + values[key]);
        if (!/^[A-Za-z0-9_.:@-]*$/.test(language)
                || pairs.some(pair => !/^[A-Z_]+=[A-Za-z0-9_.@-]+$/.test(pair)))
            return;

        root.lastError = "";
        root.applying = true;
        root.pending = values;
        root.pendingPairs = root.sameSystem(pairs) ? null : pairs;

        // 1. Los de respaldo, al archivo de Hyprland (sin contraseña).
        languageWriter.command = ["sh", "-c", root.languageScript, "sh", root.hyprPath, language];
        languageWriter.running = true;
    }

    // 2. LANG y LC_*, al sistema: solo si cambiaron.
    function applySystem(pairs): void {
        PolkitRepository.expect("Ajustes del Sistema", "cambiar el idioma y la región del sistema");
        // Los que hay que generar: cada xx_YY que no esté.
        const needed = pairs
            .map(pair => root.code(pair.split("=")[1]))
            .filter((code, index, all) => code !== "" && all.indexOf(code) === index)
            .filter(code => root.generated.indexOf(code) < 0)
            .map(code => code + ".UTF-8");

        if (root.hasUserFile) {
            root.pendingUserText = "# Lo escribe tu shell: Ajustes › Idioma y región.\n" + pairs.join("\n") + "\n";
            if (needed.length > 0) {
                writer.command = ["pkexec", "/bin/sh", "-c", root.rootScript, "sh"].concat(needed, ["--"]);
                writer.running = true;
            } else {
                root.writeUserFile();
            }
        } else if (needed.length > 0) {
            writer.command = ["pkexec", "/bin/sh", "-c", root.rootScript, "sh"].concat(needed, ["--"], pairs);
            writer.running = true;
        } else {
            writer.command = ["localectl", "set-locale"].concat(pairs);
            writer.running = true;
        }
    }

    // ¿Son los mismos LANG y LC_* que ya hay? (Agregar o quitar un idioma de
    // respaldo no los toca: entonces no hace falta contraseña.)
    function sameSystem(pairs): bool {
        const now = Object.assign({}, root.system, root.user);
        const current = Object.keys(now)
            .filter(key => /^(LANG|LC_[A-Z]+)$/.test(key) && now[key])
            .map(key => key + "=" + root.code(now[key]))
            .sort();
        const wanted = pairs.map(pair => pair.split("=")[0] + "=" + root.code(pair.split("=")[1])).sort();
        return current.join(" ") === wanted.join(" ");
    }

    // ── internos ─────────────────────────────────────────────────

    property string pendingUserText: ""
    property var pendingPairs: null
    property bool readAgain: false
    property var queued: null

    // Terminó un cambio: el siguiente de la fila, o releer los archivos.
    function next(ok): void {
        root.applying = false;
        const queued = root.queued;
        root.queued = null;
        if (!ok)
            root.pending = null;
        if (ok && queued)
            root.apply(queued);
        else
            root.refresh();
    }

    // "es_MX.UTF-8" / "es_MX.utf8" / "es_MX" → "es_MX"
    function code(value): string {
        const match = /^([a-z]{2,3}_[A-Z]{2})(\.|$|@)/.exec(String(value ?? ""));
        return match ? match[1] : "";
    }

    function parseConf(text): var {
        const out = {};
        for (const line of String(text ?? "").split("\n")) {
            const match = /^\s*([A-Z_]+)\s*=\s*"?([^"]*)"?\s*$/.exec(line);
            if (match)
                out[match[1]] = match[2];
        }
        return out;
    }

    function parseFiles(text): void {
        const hyprAt = text.indexOf("\n#hypr\n");
        const hyprText = hyprAt >= 0 ? text.slice(hyprAt + 7) : "";
        text = hyprAt >= 0 ? text.slice(0, hyprAt) : text;
        const at = text.indexOf("\n#user\n");
        const systemText = at >= 0 ? text.slice(0, at) : text;
        const userText = at >= 0 ? text.slice(at + 7) : "";
        const env = /hl\.env\(\s*"LANGUAGE"\s*,\s*"([^"]*)"\s*\)/.exec(hyprText);
        root.hypr = env ? { LANGUAGE: env[1] } : ({});
        root.system = root.parseConf(systemText);
        root.hasUserFile = userText.startsWith("#exists");
        root.user = root.hasUserFile ? root.parseConf(userText) : ({});
        root.loaded = true;
        // Lo que se estaba aplicando ya está en los archivos.
        if (!root.applying)
            root.pending = null;
    }

    function writeUserFile(): void {
        userWriter.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
                              "sh", root.userPath, root.pendingUserText];
        userWriter.running = true;
    }

    // $1: el archivo; $2: la lista (ya revisada: solo letras, _ . : @ -).
    readonly property string languageScript: [
        "set -e",
        "mkdir -p \"$(dirname \"$1\")\"",
        "{",
        "  echo '-- hypr/hosts/locale.lua'",
        "  echo '--'",
        "  echo '-- Lo escribe tu shell: Ajustes › Idioma y región. Son tus idiomas de'",
        "  echo '-- respaldo, en orden: las apps que no tienen el principal usan el'",
        "  echo '-- siguiente. Se reescribe cada vez que cambias la lista ahí.'",
        "  echo",
        "  printf 'hl.env(\"LANGUAGE\", \"%s\")\\n' \"$2\"",
        "} > \"$1.new\"",
        "mv \"$1.new\" \"$1\"",
        "if command -v hyprctl >/dev/null 2>&1; then hyprctl eval \"hl.env(\\\"LANGUAGE\\\", \\\"$2\\\")\" >/dev/null 2>&1 || true; fi",
        "exit 0"
    ].join("\n")

    // $@: los que hay que generar, "--", y los KEY=valor para localectl.
    readonly property string rootScript: [
        "set -eu",
        "gen=0",
        "while [ $# -gt 0 ] && [ \"$1\" != \"--\" ]; do",
        "  case \"$1\" in [a-z][a-z]_[A-Z][A-Z].UTF-8|[a-z][a-z][a-z]_[A-Z][A-Z].UTF-8) ;; *) exit 2 ;; esac",
        "  grep -q \"^$1 UTF-8\" /usr/share/i18n/SUPPORTED || exit 3",
        "  if ! grep -q \"^$1 UTF-8\" /etc/locale.gen; then",
        "    if grep -q \"^#[[:space:]]*$1 UTF-8\" /etc/locale.gen; then",
        "      sed -i \"s/^#[[:space:]]*\\($1 UTF-8\\)/\\1/\" /etc/locale.gen",
        "    else",
        "      printf '%s UTF-8\\n' \"$1\" >> /etc/locale.gen",
        "    fi",
        "    gen=1",
        "  fi",
        "  shift",
        "done",
        "[ \"${1:-}\" = \"--\" ] && shift",
        "for kv in \"$@\"; do",
        "  case \"$kv\" in LANG=*|LANGUAGE=*|LC_*=*) ;; *) exit 2 ;; esac",
        "  case \"${kv#*=}\" in *[!A-Za-z0-9_.:@-]*) exit 2 ;; esac",
        "done",
        "[ \"$gen\" = 1 ] && locale-gen >/dev/null",
        "[ $# -gt 0 ] && localectl set-locale \"$@\"",
        "exit 0"
    ].join("\n")

    function finish(exitCode, errors): void {
        console.log("[Idioma y región]", writer.command.slice(0, 2).join(" "), "→", exitCode, String(errors ?? "").trim());
        if (!root.applying)
            return;     // ya se rindió el Timer
        if (exitCode !== 0) {
            root.pending = null;
            const message = String(errors ?? "").trim().split("\n").pop() ?? "";
            root.lastError = exitCode === 126 || exitCode === 127 || /access denied|not authorized/i.test(message)
                ? "No se autorizó: cancelaste la contraseña, o no apareció la ventana para escribirla."
                : (message || "No se pudo cambiar el idioma.");
            root.pendingUserText = "";
            root.next(false);
            return;
        }
        if (root.hasUserFile && root.pendingUserText !== "") {
            root.writeUserFile();
            return;
        }
        root.next(true);
    }

    // Los dos archivos en una sola lectura. Con `cat` y no con FileView:
    // localectl reemplaza /etc/locale.conf por otro archivo (escribe uno
    // nuevo y lo renombra), y así se lee siempre el de ahora.
    Process {
        id: reader

        command: ["sh", "-c", "printf '#system\\n'; cat \"$1\" 2>/dev/null; "
                  + "printf '\\n#user\\n'; [ -f \"$2\" ] && { echo '#exists'; cat \"$2\"; }; "
                  + "printf '\\n#hypr\\n'; cat \"$3\" 2>/dev/null; exit 0",
                  "sh", root.systemPath, root.userPath, root.hyprPath]
        stdout: StdioCollector {
            id: readerOut

            onStreamFinished: {
                if (!root.readAgain)
                    root.parseFiles(readerOut.text);
            }
        }

        onExited: {
            if (root.readAgain) {
                root.readAgain = false;
                reader.running = true;
            }
        }
    }

    FileView {
        id: namesFile

        path: String(Quickshell.shellPath("data/system/locales.json")).replace(/^file:\/\//, "")
        onLoaded: {
            try {
                root.names = JSON.parse(namesFile.text());
            } catch (error) {
                console.warn("locales.json no se pudo leer:", error);
            }
        }
    }

    Process {
        id: lister

        command: ["sh", "-c", "localectl list-locales 2>/dev/null || locale -a 2>/dev/null"]
        stdout: StdioCollector {
            id: listerOut

            onStreamFinished: root.generated = listerOut.text.split("\n")
                .map(line => root.code(line.trim()))
                .filter((code, index, all) => code !== "" && all.indexOf(code) === index)
        }
    }

    Process {
        id: writer

        stderr: StdioCollector {
            id: writerErrors
        }
        onExited: (exitCode, exitStatus) => root.finish(exitCode, writerErrors.text)
    }

    Process {
        id: languageWriter

        stderr: StdioCollector {
            id: languageErrors
        }
        onExited: (exitCode, exitStatus) => {
            console.log("[Idioma y región] idiomas de respaldo →", exitCode, languageErrors.text.trim());
            if (exitCode !== 0) {
                root.lastError = "No se pudo escribir " + root.hyprPath + ".";
                root.next(false);
            } else if (root.pendingPairs) {
                root.applySystem(root.pendingPairs);
            } else {
                root.next(true);
            }
        }
    }

    Process {
        id: userWriter

        onExited: (exitCode, exitStatus) => {
            root.pendingUserText = "";
            if (exitCode !== 0)
                root.lastError = "No se pudo escribir ~/.config/locale.conf.";
            root.next(exitCode === 0);
        }
    }

    // Si en minuto y medio no llegó la contraseña (no hay agente de polkit,
    // o su ventana quedó escondida), se deja de esperar y se avisa.
    Timer {
        running: root.applying
        interval: 90000
        onTriggered: {
            console.warn("[Idioma y región] sin respuesta de polkit:", writer.command.join(" "));
            writer.running = false;
            root.queued = null;
            root.pending = null;
            root.applying = false;
            root.lastError = "No apareció la ventana de la contraseña. Revisa que tu agente de polkit "
                             + "(mate-polkit) esté corriendo y vuelve a intentarlo.";
        }
    }

    Component.onCompleted: root.refresh()
}
