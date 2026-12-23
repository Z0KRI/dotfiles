pragma Singleton

// REPOSITORIO: qué CLI de IA están corriendo ahora, en cualquier terminal.
//
// Linux no avisa cuando un proceso empieza o termina (sin ser root), así que
// se pregunta cada pocos segundos con ps, que solo mira /proc.
//
// Cuenta el PROGRAMA, no lo que se le pasa: un editor abriendo un archivo
// llamado "claude" no es el CLI. Claude Code y Codex son su propio programa;
// Gemini (y el lanzador de Codex) es un script que corre node, así que ahí se
// mira qué script es.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // ["claude", …], sin repetir y en orden.
    property var running: []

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
        interval: 3000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!probe.running)
                probe.running = true;
        }
    }
}
