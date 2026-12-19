pragma Singleton

// REPOSITORIO: lo que el kernel sabe de la batería de esta computadora y
// UPower no publica, más el modo de energía. Tres cosas, y ninguna decide
// nada (eso es de domain/power/BatteryHealth):
//
//   1. LEER /sys/class/power_supply/BAT*: capacidad de diseño y la de hoy
//      (de ahí sale la salud), ciclos, fabricante, modelo, tecnología y el
//      límite de carga si el equipo lo permite. Cada marca publica un
//      subconjunto distinto: lo que falte llega vacío. Unos equipos dan
//      energía (energy_*, en µWh) y otros carga (charge_*, en µAh, que se
//      pasa a Wh con el voltaje de diseño). Con dos baterías (algunas
//      ThinkPad) se suman.
//      También el historial de UPower (/var/lib/upower/history-charge-*):
//      el nivel de los últimos 10 días, para que las gráficas tengan datos
//      desde el primer día.
//   2. CAMBIAR el límite de carga. Es de root, así que va por pkexec, como
//      Ajustes › Teclado: se escribe en /sys para que valga YA, y una regla
//      de udev para que valga al reiniciar (muchos equipos lo olvidan al
//      apagarse).
//   3. EL MODO DE ENERGÍA, con powerprofilesctl (power-profiles-daemon):
//      leerlo y cambiarlo entre "power-saver", "balanced" y "performance".
//      Sin ese programa, `profile` queda vacío.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.data.session

Singleton {
    id: root

    property bool loaded: false

    // [{ name, manufacturer, model, technology, cycles, energyFull,
    //    energyDesign, threshold, thresholdFile }]
    //   energy*: en Wh (0 si no se sabe). cycles: -1 si no se sabe.
    //   threshold: el límite de carga en %, o -1 si el equipo no lo tiene.
    property var batteries: []

    // El historial de UPower: [{ t (unix), level (0-100), charging }],
    // del más viejo al más nuevo.
    property var history: []

    // "power-saver", "balanced", "performance", o "" sin power-profiles-daemon.
    property string profile: ""

    // Los modos que este equipo tiene. "performance" no está en todos: el
    // procesador tiene que poder ir más rápido que lo normal.
    property var profiles: []

    property bool applying: false
    property string lastError: ""

    function refresh(): void {
        if (reader.running)
            reader.rerun = true;
        else
            reader.running = true;
    }

    // ── límite de carga ──────────────────────────────────────────
    //
    // percent: 80 (carga optimizada) o 100 (sin límite).
    function setThreshold(percent: int): void {
        if ((percent !== 80 && percent !== 100) || writer.running)
            return;

        root.lastError = "";
        root.applying = true;
        PolkitRepository.expect("Ajustes del Sistema", "cambiar hasta dónde se carga la batería");
        writer.command = ["pkexec", "/bin/sh", "-c", root.writeScript, "sh", String(percent)];
        writer.running = true;
    }

    // Lo que corre como root. El valor va como argumento ($1) y se revisa
    // aquí adentro: nunca se pega al texto del script.
    readonly property string writeScript: [
        "set -u",
        "case \"$1\" in 80|100) ;; *) exit 2 ;; esac",
        "rule=/etc/udev/rules.d/90-dotfiles-battery.rules",
        "ok=0",
        "for bat in /sys/class/power_supply/*; do",
        "  [ \"$(cat \"$bat/type\" 2>/dev/null)\" = Battery ] || continue",
        "  for f in charge_control_end_threshold charge_stop_threshold; do",
        "    [ -w \"$bat/$f\" ] || continue",
        "    printf '%s\\n' \"$1\" > \"$bat/$f\" && ok=1",
        "    attr=$f",
        "  done",
        "done",
        "[ \"$ok\" = 1 ] || { echo 'el equipo no aceptó el límite' >&2; exit 3; }",
        "if [ \"$1\" = 100 ]; then",
        "  rm -f \"$rule\"",
        "else",
        "  mkdir -p /etc/udev/rules.d",
        "  {",
        "    echo '# Lo escribe tu shell: Ajustes › Batería › Carga optimizada. Detiene la carga'",
        "    echo '# en 80 % también después de reiniciar. Desactívala ahí y este archivo se borra.'",
        "    printf 'ACTION==\"add|change\", SUBSYSTEM==\"power_supply\", ATTR{type}==\"Battery\", ATTR{%s}=\"%s\"\\n' \"$attr\" \"$1\"",
        "  } > \"$rule\"",
        "fi"
    ].join("\n")

    // ── modo de energía ──────────────────────────────────────────
    function setProfile(name: string): void {
        if (["power-saver", "balanced", "performance"].indexOf(name) < 0 || root.profile === "")
            return;

        root.profile = name;   // optimista
        Quickshell.execDetached(["powerprofilesctl", "set", name]);
        later.restart();
    }

    // ── leer ─────────────────────────────────────────────────────
    //
    // Una línea por dato: "bat<TAB>BAT0", luego "<clave><TAB><valor>" de esa
    // batería; "hist<TAB>t<TAB>nivel<TAB>estado" para el historial y
    // "profile<TAB>…". Los archivos que no existen se saltan.
    readonly property string readScript: [
        "for bat in /sys/class/power_supply/*; do",
        "  [ \"$(cat \"$bat/type\" 2>/dev/null)\" = Battery ] || continue",
        "  [ \"$(cat \"$bat/scope\" 2>/dev/null)\" = Device ] && continue",
        "  printf 'bat\\t%s\\n' \"${bat##*/}\"",
        "  for f in manufacturer model_name serial_number technology cycle_count energy_full energy_full_design charge_full charge_full_design voltage_min_design charge_control_end_threshold charge_stop_threshold; do",
        "    [ -r \"$bat/$f\" ] && printf '%s\\t%s\\n' \"$f\" \"$(cat \"$bat/$f\" 2>/dev/null)\"",
        "  done",
        "  for f in charge_control_end_threshold charge_stop_threshold; do",
        "    [ -e \"$bat/$f\" ] && printf 'threshold_file\\t%s\\n' \"$f\" && break",
        "  done",
        "done",
        // El historial de UPower de la batería: su archivo lleva el modelo en
        // el nombre. Solo lo de los últimos 10 días.
        "model=$(cat /sys/class/power_supply/BAT*/model_name 2>/dev/null | head -n1 | tr ' ' '_')",
        "since=$(( $(date +%s) - 864000 ))",
        "if [ -n \"$model\" ]; then",
        "  for h in /var/lib/upower/history-charge-*\"$model\"*.dat; do",
        "    [ -r \"$h\" ] || continue",
        "    awk -v s=\"$since\" '$1 >= s { printf \"hist\\t%s\\t%s\\t%s\\n\", $1, $2, $3 }' \"$h\"",
        "    break",
        "  done",
        "fi",
        "p=$(powerprofilesctl get 2>/dev/null) && printf 'profile\\t%s\\n' \"$p\"",
        // `powerprofilesctl list` pone cada modo como "  balanced:" (o
        // "* balanced:" el actual); lo demás son detalles de cada uno.
        "powerprofilesctl list 2>/dev/null | sed -n 's/^[* ] *\\([a-z-]*\\):$/available\\t\\1/p'",
        "exit 0"
    ].join("\n")

    function parse(text: string): void {
        const batteries = [];
        const history = [];
        let profile = "";
        const profiles = [];
        let current = null;

        for (const line of text.split("\n")) {
            const [key, ...rest] = line.split("\t");
            const value = rest.join("\t").trim();

            if (key === "bat") {
                current = { name: value, values: {} };
                batteries.push(current);
            } else if (key === "hist" && rest.length >= 3) {
                const t = parseInt(rest[0]);
                const level = parseFloat(rest[1]);
                if (t > 0 && level >= 0)
                    history.push({ t: t, level: level, charging: rest[2] === "charging" || rest[2] === "fully-charged" });
            } else if (key === "profile") {
                profile = value;
            } else if (key === "available") {
                profiles.push(value);
            } else if (current && key !== "") {
                current.values[key] = value;
            }
        }

        root.batteries = batteries.map(root.toBattery);
        root.history = history.sort((a, b) => a.t - b.t);
        root.profile = profile;
        // Un powerprofilesctl viejo, sin `list`: al menos los dos de siempre.
        root.profiles = profiles.length > 0 ? profiles : (profile !== "" ? ["power-saver", "balanced"] : []);
        root.loaded = true;
    }

    // De los valores crudos de /sys (µWh, µAh, µV) a lo que se enseña (Wh).
    function toBattery(raw: var): var {
        const v = raw.values;
        const number = key => (v[key] !== undefined && v[key] !== "" ? parseFloat(v[key]) : NaN);
        const volts = number("voltage_min_design") / 1e6;

        const wh = (energy, charge) => {
            if (number(energy) > 0)
                return number(energy) / 1e6;
            if (number(charge) > 0 && volts > 0)
                return number(charge) / 1e6 * volts;
            return 0;
        };

        const thresholdFile = v.threshold_file ?? "";
        const threshold = thresholdFile !== "" ? parseInt(v[thresholdFile]) : NaN;

        return {
            name: raw.name,
            manufacturer: v.manufacturer ?? "",
            model: v.model_name ?? "",
            technology: v.technology ?? "",
            cycles: number("cycle_count") >= 0 ? number("cycle_count") : -1,
            energyFull: wh("energy_full", "charge_full"),
            energyDesign: wh("energy_full_design", "charge_full_design"),
            threshold: isNaN(threshold) ? -1 : threshold,
            thresholdFile: thresholdFile
        };
    }

    Process {
        id: reader

        property bool rerun: false

        command: ["sh", "-c", root.readScript]

        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }

        onExited: (exitCode, exitStatus) => {
            if (reader.rerun) {
                reader.rerun = false;
                reader.running = true;
            }
        }
    }

    Process {
        id: writer

        stderr: StdioCollector {
            id: writerErrors
        }

        onExited: (exitCode, exitStatus) => {
            root.applying = false;
            // 126/127: cancelaste la contraseña o no hay agente de polkit.
            if (exitCode === 126 || exitCode === 127)
                root.lastError = "No se cambió: se canceló la contraseña.";
            else if (exitCode !== 0)
                root.lastError = "El equipo no aceptó el límite de carga"
                                 + (writerErrors.text.trim() !== "" ? " (" + writerErrors.text.trim() + ")" : "") + ".";
            root.refresh();
        }
    }

    Timer {
        id: later
        interval: 600
        onTriggered: root.refresh()
    }
}
