pragma Singleton

// REPOSITORIO: el único que habla con caps-caret (caps-caret.c, en esta
// carpeta; su cabecera explica por qué hace falta y qué manda, y
// caps-caret.sh lo compila la primera vez) y con caps-focus.py (el campo de
// texto con el foco, por accesibilidad, para las apps donde caps-caret no
// basta). Capa de datos: trae Bloq Mayús, si la pastilla está debajo del
// cursor de texto y qué campo tiene el foco. Qué se enseña y cómo se ve lo
// decide domain/input/CapsLock.
//
// caps-caret también hace la autocorrección (solo puede haber un método de
// entrada, y es él): aquí se le dice si corregir, qué palabras aprendiste y
// cómo se ve su burbuja. Las reglas son de domain/input/Autocorrect.
//
// La pastilla de debajo del cursor de texto la dibuja el propio caps-caret
// (es la ventana emergente de un método de entrada: solo él puede ponerla
// ahí). Por eso este repositorio le pasa cómo se ve (`setStyle`), y se lo
// vuelve a pasar cada vez que arranca.
//
// caps-caret también les da a las apps de la familia Chromium (Chrome, Code y
// los demás Electron) el acuse que esperan antes de decir dónde está su cursor: ver `ack`
// en caps-caret.c. Y deshace una corrección en dos pasos (ver `undo` ahí).
//
// caps-caret vive lo que la shell: está quieto esperando a Hyprland y lee la
// luz de Bloq Mayús cada 120 ms. caps-focus arranca la primera vez que
// activas Bloq Mayús y desde ahí también vive lo que la shell, pero solo
// pregunta por el campo de texto mientras se le pide (`watchFocus`). Si se caen,
// vuelven a arrancar a los pocos segundos; si se caen nada más arrancar
// varias veces seguidas (no compila, falta un paquete), dejan de intentarlo
// hasta reiniciar la shell.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/input/caps-caret.sh")

    property bool capsOn: false

    // La pastilla está debajo del cursor de texto (la app dijo dónde está).
    property bool atCaret: false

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
        lines += "shift " + root.shift.x + " " + root.shift.y + "\n";
        lines += "hide " + (root.hidden ? 1 : 0) + "\n";
        helper.write(lines);
    }

    // ── Autocorrección ──

    // Hay hunspell y diccionario (lo dice caps-caret al arrancar).
    property bool spelling: false

    property bool correcting: false
    property bool paused: false
    property var learned: []
    property var bubble: null

    // Rechazaste la corrección de esta palabra.
    signal learnedWord(word: string)
    // La app activa no hizo bien un cambio.
    signal changeFailed()

    function setCorrecting(on: bool): void {
        root.correcting = on;
        root.sendLines("correct " + (on ? 1 : 0) + "\n");
    }

    // En pausa sigue siendo el método de entrada, solo que sin corregir:
    // soltar el lugar y pedirlo con cada cambio de ventana sería peor.
    function setPaused(on: bool): void {
        root.paused = on;
        root.sendLines("pause " + (on ? 1 : 0) + "\n");
    }

    function setLearned(words: var): void {
        root.learned = words;
        root.sendLines(root.learnedLines());
    }

    function setBubble(style: var): void {
        root.bubble = style;
        root.sendLines(root.bubbleLines());
    }

    function learnedLines(): string {
        let lines = "forget 1\n";
        for (const word of root.learned)
            lines += "learn " + word + "\n";
        return lines;
    }

    function bubbleLines(): string {
        let lines = "";
        for (const key in root.bubble ?? {})
            lines += key + " " + root.bubble[key] + "\n";
        return lines;
    }

    function sendLines(lines: string): void {
        if (helper.running && lines !== "")
            helper.write(lines);
    }

    // Cuánto mover la pastilla de caps-caret (la esquina de un popover de
    // GTK4; ver la cabecera de caps-caret.c). (0, 0) = donde la pone Hyprland.
    property point shift: Qt.point(0, 0)

    function setShift(x: int, y: int): void {
        if (root.shift.x === x && root.shift.y === y)
            return;
        root.shift = Qt.point(x, y);
        if (helper.running)
            helper.write("shift " + x + " " + y + "\n");
    }

    // Que caps-caret no enseñe su pastilla porque la dibuja la shell (ver
    // la cabecera de caps-caret.c).
    property bool hidden: false

    function setHidden(on: bool): void {
        if (root.hidden === on)
            return;
        root.hidden = on;
        if (helper.running)
            helper.write("hide " + (on ? 1 : 0) + "\n");
    }

    // El campo de texto con el foco, por accesibilidad: { pid, caret, popup }
    // en coordenadas de su ventana, o null. Ver la cabecera de caps-focus.py.
    property var field: null

    // Que caps-focus pregunte (Bloq Mayús encendido) o se quede quieto. El
    // pid es el de la ventana activa: ahí busca el campo con el foco.
    property bool watching: false
    property int watchedPid: 0

    function watchFocus(on: bool, pid: int): void {
        root.watching = on;
        root.watchedPid = pid;
        if (!on)
            root.field = null;
        if (focusWatcher.running)
            focusWatcher.write(root.watchLine());
        else if (on && !focusRestart.running && root.focusFailures < 3)
            focusWatcher.running = true;
    }

    function watchLine(): string {
        return root.watching ? "active 1 " + root.watchedPid + "\n" : "active 0\n";
    }

    // Las apps (Code, Zen, Qt) solo exponen su accesibilidad si al ARRANCAR
    // ya está encendida en el sistema. Se enciende aquí, con la shell, aunque
    // caps-focus no arranque hasta la primera vez que actives Bloq Mayús: si
    // ya estuviera escuchando cuando la shell se registra, Qt suelta un aviso
    // en el log.
    Process {
        command: ["busctl", "--user", "set-property", "org.a11y.Bus", "/org/a11y/bus",
            "org.a11y.Status", "IsEnabled", "b", "true"]
        running: true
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
                root.sendLines(root.bubbleLines() + root.learnedLines()
                               + "pause " + (root.paused ? 1 : 0) + "\n"
                               + "correct " + (root.correcting ? 1 : 0) + "\n");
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
                if (message.spelling !== undefined)
                    root.spelling = message.spelling === true;
                if (message.learned)
                    root.learnedWord(message.learned);
                if (message.broken)
                    root.changeFailed();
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
            root.spelling = false;
            // Se cayó al arrancar: a la tercera, ya no se insiste.
            root.quickFailures = Date.now() - root.startedAt < 5000 ? root.quickFailures + 1 : 0;
            if (root.quickFailures < 3)
                restart.start();
            else
                console.warn("caps-caret: no arranca; no habrá indicador de Bloq Mayús ni autocorrección");
        }
    }

    Timer {
        id: restart

        interval: 3000
        onTriggered: helper.running = true
    }

    // ── caps-focus ──

    property real focusStartedAt: 0
    property int focusFailures: 0

    Process {
        id: focusWatcher

        command: ["python3", "-I", Quickshell.shellPath("data/input/caps-focus.py")]
        stdinEnabled: true

        onRunningChanged: {
            if (focusWatcher.running) {
                root.focusStartedAt = Date.now();
                focusWatcher.write(root.watchLine());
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
                if (message.focus !== undefined && root.watching)
                    root.field = message.focus;
                if (message.error)
                    console.warn("caps-focus:", message.error);
            }
        }

        onExited: (code, status) => {
            root.field = null;
            root.focusFailures = Date.now() - root.focusStartedAt < 5000 ? root.focusFailures + 1 : 0;
            if (root.focusFailures < 3)
                focusRestart.start();
            else
                console.warn("caps-focus: no arranca; en Code y en los popovers de GTK no habrá indicador de Bloq Mayús");
        }
    }

    Timer {
        id: focusRestart

        interval: 3000
        onTriggered: focusWatcher.running = true
    }
}
