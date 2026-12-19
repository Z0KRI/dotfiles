pragma Singleton

// REPOSITORIO: la fecha, la hora y la zona horaria del SISTEMA (no las de
// la barra: esas son de Clock). Todo va por systemd-timedated con
// `timedatectl`, así que no hace falta pkexec: timedated le pregunta a polkit
// y tu agente (mate-polkit) te pide la contraseña cuando toca. install.sh
// deja que el grupo wheel cambie la ZONA sin contraseña (como GNOME), para
// que la zona automática no te interrumpa al viajar. La hora sí la pide.
//
//   1. LEER: `timedatectl show` (zona, NTP, si está sincronizada) y de
//      systemd-timesyncd el servidor ("time.apple.com" en macOS).
//   2. LA LISTA DE ZONAS: `timedatectl list-timezones`, con la diferencia
//      con UTC de cada una (TZ=… date +%z). Solo se pide al abrir la hoja.
//   3. CAMBIAR: set-ntp, set-timezone y set-time.
//   4. ADIVINAR LA ZONA por tu IP (para "zona horaria automática"): ipapi.co
//      y, si no responde, worldtimeapi.org. Nada más se pide la zona: no se
//      guarda ni se manda nada tuyo.
//
// Los nombres en español ("Ciudad de México · México · Hora central") vienen
// de zones.json, junto a este archivo; lo genera data/system/names.py con los
// datos de CLDR (los mismos que usan macOS y Android).

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    property string timezone: ""
    property string offset: ""            // "-0600"
    property string abbreviation: ""      // "CST"
    property bool ntp: false
    property bool canNtp: true
    property bool synced: false
    property string server: ""
    property bool loaded: false

    // [{ zone, offset }], al pedirlas.
    property var zones: []
    property bool zonesLoading: false

    // { "America/Mexico_City": ["Ciudad de México", "México", "Hora central"] }
    property var names: ({})

    property bool applying: false
    property string lastError: ""

    signal located(string zone)

    // ── leer ─────────────────────────────────────────────────────
    function refresh(): void {
        if (reader.running)
            return;
        reader.running = true;
    }

    function loadZones(): void {
        if (root.zones.length > 0 || zonesProc.running)
            return;
        root.zonesLoading = true;
        zonesProc.running = true;
    }

    // ── cambiar ──────────────────────────────────────────────────
    function setNtp(on): void {
        PolkitRepository.expect("Ajustes del Sistema", on ? "ajustar la fecha y la hora automáticamente"
                                                          : "dejar de ajustar la hora automáticamente");
        root.run(["timedatectl", "set-ntp", on ? "true" : "false"]);
    }

    function setTimezone(zone): void {
        if (!/^[A-Za-z0-9_+\-]+(\/[A-Za-z0-9_+\-]+)*$/.test(zone))
            return;
        PolkitRepository.expect("Ajustes del Sistema", "cambiar la zona horaria");
        root.run(["timedatectl", "set-timezone", zone]);
    }

    // date: un Date de JS, en hora local.
    function setTime(date): void {
        const text = Qt.formatDateTime(date, "yyyy-MM-dd HH:mm:ss");
        PolkitRepository.expect("Ajustes del Sistema", "cambiar la fecha y la hora");
        root.run(["timedatectl", "set-time", text]);
    }

    function locate(): void {
        if (!locator.running)
            locator.running = true;
    }

    // ── internos ─────────────────────────────────────────────────
    function run(command): void {
        if (writer.running)
            return;
        root.lastError = "";
        root.applying = true;
        writer.command = command;
        writer.running = true;
    }

    readonly property string readScript: [
        "timedatectl show 2>/dev/null",
        "printf 'Server=%s\\n' \"$(timedatectl show-timesync -p ServerName --value 2>/dev/null)\"",
        "printf 'Offset=%s\\nAbbreviation=%s\\n' \"$(date +%z)\" \"$(date +%Z)\"",
        "exit 0"
    ].join("\n")

    readonly property string zonesScript: [
        "timedatectl list-timezones 2>/dev/null | while IFS= read -r z; do",
        "  printf '%s\\t%s\\n' \"$z\" \"$(TZ=$z date +%z)\"",
        "done",
        "exit 0"
    ].join("\n")

    readonly property string locateScript: [
        "z=$(curl -fsS --max-time 6 https://ipapi.co/timezone 2>/dev/null)",
        "case \"$z\" in */*|UTC) ;; *) z=$(curl -fsS --max-time 6 https://worldtimeapi.org/api/ip 2>/dev/null "
            + "| sed -n 's/.*\"timezone\":\"\\([^\"]*\\)\".*/\\1/p') ;; esac",
        "printf '%s\\n' \"$z\""
    ].join("\n")

    function parse(text): void {
        const values = {};
        for (const line of text.split("\n")) {
            const at = line.indexOf("=");
            if (at > 0)
                values[line.slice(0, at)] = line.slice(at + 1);
        }
        root.timezone = values.Timezone ?? "";
        root.ntp = values.NTP === "yes";
        root.canNtp = values.CanNTP !== "no";
        root.synced = values.NTPSynchronized === "yes";
        root.server = values.Server ?? "";
        root.offset = values.Offset ?? "";
        root.abbreviation = values.Abbreviation ?? "";
        root.loaded = true;
    }

    function parseZones(text): void {
        root.zones = text.split("\n")
            .map(line => line.split("\t"))
            .filter(parts => parts.length === 2 && parts[0] !== "")
            .map(parts => ({ zone: parts[0], offset: parts[1] }));
        root.zonesLoading = false;
    }

    Process {
        id: reader

        command: ["sh", "-c", root.readScript]
        stdout: StdioCollector {
            id: readerOut

            onStreamFinished: root.parse(readerOut.text)
        }
    }

    Process {
        id: zonesProc

        command: ["sh", "-c", root.zonesScript]
        stdout: StdioCollector {
            id: zonesOut

            onStreamFinished: root.parseZones(zonesOut.text)
        }
    }

    Process {
        id: writer

        stderr: StdioCollector {
            id: writerErrors
        }

        onExited: (exitCode, exitStatus) => {
            root.applying = false;
            if (exitCode !== 0) {
                const message = writerErrors.text.trim().split("\n").pop() ?? "";
                if (/access denied|not authorized|authentication/i.test(message) || exitCode === 126)
                    root.lastError = "No se cambió: se canceló la contraseña.";
                else if (/automatic time synchronization/i.test(message))
                    root.lastError = "Primero apaga «Ajustar fecha y hora automáticamente».";
                else
                    root.lastError = message || "No se pudo cambiar.";
            }
            root.refresh();
        }
    }

    Process {
        id: locator

        command: ["sh", "-c", root.locateScript]
        stdout: StdioCollector {
            id: locatorOut

            onStreamFinished: {
                const zone = locatorOut.text.trim();
                if (zone !== "")
                    root.located(zone);
            }
        }
    }

    FileView {
        id: namesFile

        path: String(Quickshell.shellPath("data/time/zones.json")).replace(/^file:\/\//, "")
        onLoaded: {
            try {
                root.names = JSON.parse(namesFile.text());
            } catch (error) {
                console.warn("zones.json no se pudo leer:", error);
            }
        }
    }

    Component.onCompleted: root.refresh()
}
