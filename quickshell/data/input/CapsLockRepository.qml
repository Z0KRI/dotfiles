pragma Singleton

// REPOSITORIO: el único que habla con caps-caret (caps-caret.c, en esta
// carpeta; su cabecera explica por qué hace falta y qué manda, y
// caps-caret.sh lo compila la primera vez). Capa de datos: trae Bloq Mayús, si
// la pastilla ya está debajo del cursor de texto y, cuando se le pide, dónde
// está el puntero. Qué se enseña y cómo se ve lo decide domain/input/CapsLock.
//
// La pastilla de debajo del cursor de texto la dibuja el propio caps-caret
// (es la ventana emergente de un método de entrada: solo él puede ponerla
// ahí). Por eso este repositorio le pasa cómo se ve (`setStyle`), y se lo
// vuelve a pasar cada vez que arranca.
//
// El proceso vive lo que la shell: está quieto esperando a Hyprland y lee la
// luz de Bloq Mayús cada 120 ms. Si se cae, vuelve a arrancar a los pocos
// segundos; si se cae nada más arrancar varias veces seguidas (no compila,
// falta un paquete), deja de intentarlo hasta reiniciar la shell.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/input/caps-caret.sh")

    property bool capsOn: false

    // La pastilla está debajo del cursor de texto (la app dijo dónde está).
    property bool atCaret: false

    // Dónde está el puntero (en el escritorio, como lo cuenta Hyprland), o
    // null mientras no se ha preguntado.
    property var pointer: null

    function askPointer(): void {
        if (!pointerProbe.running)
            pointerProbe.running = true;
    }

    // Cómo se ve la pastilla: { width, height, icon, below, color, glyph,
    // font, open, close, overshoot }. Ver la cabecera de caps-caret.c.
    property var style: null

    function setStyle(style): void {
        root.style = style;
        root.sendStyle();
    }

    function sendStyle(): void {
        if (!helper.running || !root.style)
            return;
        let lines = "";
        for (const key in root.style)
            lines += key + " " + root.style[key] + "\n";
        helper.write(lines);
    }

    // ── El proceso ──

    property real startedAt: 0
    property int quickFailures: 0

    Process {
        id: helper

        command: ["sh", root.script]
        running: true
        stdinEnabled: true

        onRunningChanged: {
            if (helper.running) {
                root.startedAt = Date.now();
                root.sendStyle();
            }
        }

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
                    root.atCaret = message.caret === true;
                if (message.error)
                    console.warn("caps-caret:", message.error);
            }
        }

        onExited: (code, status) => {
            root.atCaret = false;
            // Se cayó al arrancar: a la tercera, ya no se insiste.
            root.quickFailures = Date.now() - root.startedAt < 5000 ? root.quickFailures + 1 : 0;
            if (root.quickFailures < 3)
                restart.start();
            else
                console.warn("caps-caret: no arranca; el indicador de Bloq Mayús irá junto al puntero");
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
