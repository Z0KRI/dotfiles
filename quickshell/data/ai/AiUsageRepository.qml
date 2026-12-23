pragma Singleton

// REPOSITORIO: el único que corre ai-usage.py (en esta carpeta; su cabecera
// dice qué imprime y cuándo sale un CLI). Capa de datos: trae la lista tal
// cual; qué se enseña lo decide domain/ai/AiUsage.
//
// El script corre, imprime una línea y termina. Solo se corre mientras
// `wanted` (la tira se va a ver), cada `interval` ms: el uso cambia despacio y
// preguntar más seguido no aporta.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/ai/ai-usage.py")
    readonly property int interval: 5 * 60 * 1000

    // Si no se pudo leer ninguno, se reintenta antes. Pasa al abrir Claude
    // Code con la sesión caducada: tarda un momento en renovarla.
    readonly property int retryInterval: 60 * 1000

    // ¿Hace falta? Lo pone domain/ai/AiUsage.
    property bool wanted: false

    // Cuándo se leyó por última vez (ms).
    property double lastRead: 0

    readonly property bool hasData: root.clis.some(cli => (cli.limits ?? []).length > 0)

    // Datos de ejemplo en vez de los de verdad (qs ipc call usage demo).
    property bool demo: false

    // [{ id, name, mark, limits: [{ label, percent, resetsAt }] }]
    property var clis: []

    function refresh(): void {
        if (probe.running)
            return;
        root.lastRead = Date.now();
        probe.running = true;
    }

    // Leer solo si lo que hay ya es viejo: entrar y salir de la página de
    // Claude no debe mandar una consulta cada vez.
    function refreshIfStale(): void {
        if (Date.now() - root.lastRead >= (root.hasData ? root.interval : root.retryInterval))
            root.refresh();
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
        interval: 15 * 1000
        repeat: true
        running: root.wanted
        triggeredOnStart: true
        onTriggered: root.refreshIfStale()
    }
}
