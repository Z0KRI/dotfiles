pragma Singleton

// REPOSITORIO: qué programas TUYOS están usando procesador ahora mismo, para
// "Apps que usan mucha energía" del menú de la batería (como en macOS).
//
// En una laptop, energía es casi lo mismo que procesador. Se le pregunta a
// `top` en modo texto: dos vueltas con medio segundo entre ellas, y vale la
// segunda (la primera promedia desde que arrancó cada programa, que no dice
// nada de AHORA). Solo tu usuario: lo del sistema no lo puedes cerrar tú.
//
// Entrega [{ command, cpu }] con cpu en % de UN núcleo (puede pasar de 100
// si usa varios). Qué cuenta como "mucha" y cómo se llama la app lo decide
// domain/power/EnergyUsage.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var processes: []
    property bool loaded: false

    function sample(): void {
        if (!probe.running)
            probe.running = true;
    }

    Process {
        id: probe

        // De la segunda vuelta de top, los que pasan de 1 %: "comando<TAB>cpu".
        command: ["sh", "-c",
            "LC_ALL=C top -b -n 2 -d 0.5 -o %CPU -w 512 -u \"$(id -un)\" 2>/dev/null"
            + " | awk '/^top -/{n++} n==2 && $1 ~ /^[0-9]+$/ && $9+0 >= 1 { cmd=$12; for (i = 13; i <= NF; i++) cmd = cmd \" \" $i; printf \"%s\\t%s\\n\", cmd, $9 }'"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.processes = this.text.split("\n")
                    .filter(line => line.indexOf("\t") > 0)
                    .map(line => {
                        const [command, cpu] = line.split("\t");
                        return { command: command, cpu: parseFloat(cpu.replace(",", ".")) || 0 };
                    });
                root.loaded = true;
            }
        }
    }
}
