pragma Singleton

// REPOSITORIO: el único que corre ai-usage.py (en esta carpeta; su cabecera
// dice qué imprime y cuándo sale un CLI). Capa de datos: trae la lista tal
// cual; qué se enseña lo decide domain/ai/AiUsage.
//
// El script corre, imprime una línea y termina. Se vuelve a correr cada
// `interval` ms: el uso cambia despacio y preguntar más seguido no aporta.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/ai/ai-usage.py")
    readonly property int interval: 5 * 60 * 1000

    // Datos de ejemplo en vez de los de verdad (qs ipc call usage demo).
    property bool demo: false

    // [{ id, name, mark, limits: [{ label, percent, resetsAt }] }]
    property var clis: []

    function refresh(): void {
        if (!probe.running)
            probe.running = true;
    }

    onDemoChanged: {
        probe.running = false;
        again.restart();
    }

    Process {
        id: probe

        command: root.demo ? ["python3", "-I", root.script, "--demo"]
                           : ["python3", "-I", root.script]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const message = JSON.parse(this.text);
                    root.clis = Array.isArray(message.clis) ? message.clis : [];
                } catch (e) {
                    console.warn("ai-usage: no se pudo leer la salida");
                }
            }
        }
    }

    // Tras cambiar a demo (o volver), correr ya, cuando el anterior terminó.
    Timer {
        id: again

        interval: 50
        onTriggered: root.refresh()
    }

    Timer {
        interval: root.interval
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
