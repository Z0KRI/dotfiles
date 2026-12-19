pragma Singleton

// REPOSITORIO: los atajos que tienes atados en Hyprland. El único que habla
// con binds.py, que está en esta misma carpeta y en su cabecera explica por
// qué lee el archivo de configuración en vez de preguntarle a `hyprctl`.
//
// Capa de datos: transporte y nada más. Agrupar, buscar y decidir cómo se
// pintan las teclas es cosa de domain/shortcuts/Shortcuts.
//
// La lista se lee UNA vez y se guarda: tus atajos no cambian mientras la
// sesión corre, y volver a lanzar un proceso cada vez que abres la chuleta se
// nota al abrirla. Cuando el archivo cambia, FileView avisa y se vuelve a
// leer sola — así `hyprctl reload` y la chuleta dicen lo mismo.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/hyprland/binds.py")
    // La misma cuenta que KeyboardRulesRepository: respeta XDG_CONFIG_HOME
    // si lo tienes puesto, y si no, ~/.config.
    readonly property string hyprDir: (Quickshell.env("XDG_CONFIG_HOME")
                                       || (Quickshell.env("HOME") + "/.config")) + "/hypr"
    readonly property string config: root.hyprDir + "/theme/config/keybindings.lua"

    // Cada atajo: { teclas: [...], combo, accion, detalle, seccion }.
    property var all: []

    // Ya se leyó al menos una vez (aunque saliera vacío).
    property bool ready: false

    // Lo que falló, para poder decirlo en pantalla en vez de enseñar una
    // lista vacía sin explicación.
    property string error: ""

    function reload(): void {
        if (reader.running)
            return;

        reader.running = true;
    }

    function parse(text): void {
        root.ready = true;

        if (!text || text.trim() === "") {
            root.error = "No se pudo leer la configuración de atajos";
            root.all = [];
            return;
        }

        try {
            const payload = JSON.parse(text);
            root.all = payload.atajos ?? [];
            root.error = "";
        } catch (e) {
            root.error = "La lista de atajos llegó ilegible";
            root.all = [];
        }
    }

    Process {
        id: reader

        // La ruta va por argumento y no se deja en el valor por defecto del
        // script: así el archivo que se LEE y el que se VIGILA son el mismo
        // aunque tengas XDG_CONFIG_HOME puesto en otro lado.
        //
        // `-I`: Python no mira la carpeta del script ni las variables de
        // entorno para importar. Un `json.py` tirado al lado no se ejecuta.
        command: ["python3", "-I", root.script, root.config]
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    // Si tocas tus atajos, la chuleta se entera. No hace falta reiniciar la
    // shell ni volver a abrirla: `watchChanges` avisa y se relee.
    FileView {
        path: root.config
        watchChanges: true

        onFileChanged: reloadDelay.restart()
    }

    // Un editor guarda en varios pasos (escribe, renombra), así que el aviso
    // llega dos o tres veces seguidas. Se espera un momento y se lee una vez.
    Timer {
        id: reloadDelay

        interval: 400
        onTriggered: root.reload()
    }
}
