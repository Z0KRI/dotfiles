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

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string userPath: root.home + "/.config/locale.conf"
    property string systemPath: "/etc/locale.conf"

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

    // Lo que valdrá en la próxima sesión.
    readonly property var effective: Object.assign({}, root.system, root.user)

    property bool applying: false
    property string lastError: ""

    // ── leer ─────────────────────────────────────────────────────
    function refresh(): void {
        systemFile.reload();
        userFile.reload();
        if (!lister.running)
            lister.running = true;
    }

    // ── cambiar ──────────────────────────────────────────────────
    //
    // values: { LANG: "es_MX.UTF-8", LANGUAGE: "es_MX:es:en_US:en", LC_TIME: … }
    // Lo que no venga se quita (como hace localectl).
    function apply(values): void {
        if (root.applying)
            return;

        const pairs = Object.keys(values)
            .filter(key => /^(LANG|LANGUAGE|LC_[A-Z]+)$/.test(key) && values[key])
            .map(key => key + "=" + values[key]);
        if (pairs.some(pair => !/^[A-Z_]+=[A-Za-z0-9_.:@-]+$/.test(pair)))
            return;

        // Los que hay que generar: cada xx_YY de LANG y LC_* que no esté.
        const needed = Object.keys(values)
            .filter(key => key !== "LANGUAGE" && values[key])
            .map(key => root.code(values[key]))
            .filter((code, index, all) => code !== "" && all.indexOf(code) === index)
            .filter(code => root.generated.indexOf(code) < 0)
            .map(code => code + ".UTF-8");

        root.lastError = "";
        root.applying = true;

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

    // ── internos ─────────────────────────────────────────────────

    property string pendingUserText: ""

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

    function writeUserFile(): void {
        userWriter.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
                              "sh", root.userPath, root.pendingUserText];
        userWriter.running = true;
    }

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
        if (exitCode !== 0) {
            const message = String(errors ?? "").trim().split("\n").pop() ?? "";
            root.lastError = exitCode === 126 || exitCode === 127 || /access denied|not authorized/i.test(message)
                ? "No se cambió: se canceló la contraseña."
                : (message || "No se pudo cambiar el idioma.");
            root.pendingUserText = "";
            root.applying = false;
            root.refresh();
            return;
        }
        if (root.hasUserFile && root.pendingUserText !== "") {
            root.writeUserFile();
            return;
        }
        root.applying = false;
        root.refresh();
    }

    FileView {
        id: systemFile

        path: root.systemPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.system = root.parseConf(systemFile.text());
            root.loaded = true;
        }
        onLoadFailed: root.loaded = true
    }

    FileView {
        id: userFile

        path: root.userPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.user = root.parseConf(userFile.text());
            root.hasUserFile = true;
        }
        onLoadFailed: {
            root.user = ({});
            root.hasUserFile = false;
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
        id: userWriter

        onExited: (exitCode, exitStatus) => {
            root.pendingUserText = "";
            if (exitCode !== 0)
                root.lastError = "No se pudo escribir ~/.config/locale.conf.";
            root.applying = false;
            root.refresh();
        }
    }

    Component.onCompleted: lister.running = true
}
