pragma Singleton

// REPOSITORIO: el único que habla con caps-caret.py (en esta carpeta; su
// cabecera explica por qué hace falta y qué manda). Capa de datos: trae
// Bloq Mayús, el cursor de texto y, cuando se le pide, dónde está el puntero.
// Qué se enseña y dónde lo decide domain/input/CapsLock.
//
// El proceso vive lo que la shell: está quieto esperando eventos de
// accesibilidad y lee la luz de Bloq Mayús cada 120 ms. Si se cae, vuelve a
// arrancar a los pocos segundos.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/input/caps-caret.py")

    property bool capsOn: false

    // { x, y, w, h, pid }, relativo a la ventana de la app; o null.
    property var caret: null

    // Dónde está el puntero (en el escritorio, como lo cuenta Hyprland), o
    // null mientras no se ha preguntado.
    property var pointer: null

    function askPointer(): void {
        if (!pointerProbe.running)
            pointerProbe.running = true;
    }

    Process {
        id: helper

        command: ["python3", "-I", root.script]
        running: true

        stdout: SplitParser {
            onRead: line => {
                let message;
                try {
                    message = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (message.caps !== undefined)
                    root.capsOn = message.caps === true;
                if (message.caret !== undefined)
                    root.caret = message.caret;
                if (message.error)
                    console.warn("caps-caret:", message.error);
            }
        }

        onExited: (code, status) => {
            root.caret = null;
            restart.start();
        }
    }

    Timer {
        id: restart

        interval: 3000
        onTriggered: helper.running = true
    }

    Process {
        id: pointerProbe

        command: ["hyprctl", "cursorpos", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const p = JSON.parse(this.text);
                    root.pointer = { x: p.x, y: p.y };
                } catch (e) {
                    root.pointer = null;
                }
            }
        }
    }
}
