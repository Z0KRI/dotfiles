pragma Singleton

// REPOSITORIO: qué CLI de IA están corriendo ahora, en cualquier terminal.
//
// Linux no avisa cuando un proceso empieza o termina (sin ser root), así que
// se pregunta con ps, que solo mira /proc. Cada consulta es lanzar un
// programa, y hacerlo siempre cada 3 s era más de la mitad de lo que gastaba
// la shell en reposo. Así que el ritmo depende de si hace falta:
//   - rápido (3 s) mientras alguien lo mira (`attentive`) y un rato después de
//     que se abra o se cierre una ventana, que es cuando suele arrancar o
//     terminar un CLI;
//   - lento (15 s) el resto del tiempo;
//   - nada mientras `paused` (la pantalla bloqueada).
// Quién mira y cuándo se pausa lo decide domain/ai/AiUsage.
//
// Cuenta el PROGRAMA, no lo que se le pasa: un editor abriendo un archivo
// llamado "claude" no es el CLI. Claude Code y Codex son su propio programa;
// Gemini (y el lanzador de Codex) es un script que corre node, así que ahí se
// mira qué script es.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    // ["claude", …], sin repetir y en orden.
    property var running: []

    property bool attentive: false
    property bool paused: false

    // Al volver (desbloqueaste), se pregunta ya.
    onPausedChanged: {
        if (!root.paused)
            root.ask();
    }

    function ask(): void {
        if (!probe.running)
            probe.running = true;
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "openwindow" || event.name === "closewindow")
                eager.restart();
        }
    }

    // El rato de ritmo rápido tras abrirse o cerrarse una ventana.
    Timer {
        id: eager

        interval: 30000
    }

    // "claude", "codex", "gemini" o "", según la línea de órdenes.
    function cliOf(args: string): string {
        const words = args.trim().split(/\s+/);
        const base = path => String(path ?? "").split("/").pop();

        let program = words[0];
        if (/^(node|bun)$/.test(base(program))) {
            program = words.slice(1).find(word => !word.startsWith("-")) ?? "";
            if (/\/@google\/gemini-cli\//.test(program))
                return "gemini";
        }
        const found = /^(claude|codex|gemini)(\.js)?$/.exec(base(program));
        return found ? found[1] : "";
    }

    Process {
        id: probe

        // x: los tuyos, tengan terminal o no.
        command: ["ps", "xo", "args="]

        stdout: StdioCollector {
            onStreamFinished: {
                const names = this.text.split("\n").map(root.cliOf).filter(name => name !== "");
                const next = Array.from(new Set(names)).sort();
                // Solo si cambió: asignar otra lista igual haría recalcular
                // la tira cada vez.
                if (next.join() !== root.running.join())
                    root.running = next;
            }
        }
    }

    Timer {
        interval: root.attentive || eager.running ? 3000 : 15000
        repeat: true
        running: !root.paused
        triggeredOnStart: true
        onTriggered: root.ask()
    }
}
