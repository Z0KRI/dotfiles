// REPOSITORIO: herramientas de captura.
//   - Recorte: slurp (eliges la zona) + grim (la captura) + wl-copy.
//   - Pantalla: grim -o <monitor> + wl-copy.
//   - Selector de color: hyprpicker.
//
// Las dos capturas comparten el mismo final (_shoot): solo cambia qué se le
// pide a grim.
//
// El cursor: con `no_hardware_cursors` (hypr/hyprland.lua) Hyprland lo dibuja
// dentro de la imagen de la pantalla, y grim se lo lleva. Mientras `shooting`
// es true, modules/capture pone encima un velo transparente que pide "sin
// cursor". La foto espera a que se note.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Se está tomando la foto: que no haya cursor en la pantalla.
    property bool shooting: false

    // Lo de la captura en marcha: carpeta, archivo y qué se le pide a grim.
    property string _folder: ""
    property string _name: ""
    property var _target: []

    // Guarda en <Imágenes>/<folder>/<name> y copia al portapapeles.
    // Si cancelas la selección con Esc, no pasa nada.
    function screenshotRegion(folder, name): void {
        if (picker.running || root.shooting)
            return;
        root._folder = folder;
        root._name = name;
        picker.running = true;
    }

    // La pantalla entera de un monitor (su nombre de Hyprland, p. ej. HDMI-A-1).
    // Sin nombre, todas las pantallas en una sola imagen.
    function screenshotOutput(output, folder, name): void {
        if (picker.running || root.shooting)
            return;
        root._folder = folder;
        root._name = name;
        root._shoot(output ? ["-o", output] : []);
    }

    function pickColor(): void {
        Quickshell.execDetached(["hyprpicker", "--autocopy"]);
    }

    function _shoot(target): void {
        root._target = target;
        root.shooting = true;
        settle.restart();
    }

    Process {
        id: picker

        // Sin entrada: si le llega una que no es una terminal, slurp espera
        // ahí una lista de zonas y no enseña nada. Un Process le deja una
        // abierta, y se quedaría esperando para siempre.
        command: ["sh", "-c", "exec slurp </dev/null"]
        stdout: StdioCollector {
            id: region
        }
        onExited: exitCode => {
            const area = region.text.trim();
            if (exitCode === 0 && area !== "")
                root._shoot(["-g", area]);
        }
    }

    // Unos cuadros para que el velo salga y el cursor se vaya. El marco de
    // slurp no necesita espera: la regla "slurp-sin-desvanecer" de Hyprland
    // (workspace_windows_rules.lua) lo quita de golpe.
    Timer {
        id: settle

        interval: 120
        onTriggered: camera.running = true
    }

    // Los datos van como argumentos ($1 carpeta, $2 archivo, el resto para
    // grim) y no pegados al texto del script: un nombre con espacios o
    // comillas no rompe nada. Con tope de tiempo: si grim se atora, el velo no
    // se queda puesto.
    Process {
        id: camera

        command: ["sh", "-c",
            'dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/$1"; '
            + 'file="$dir/$2"; shift 2; '
            + 'mkdir -p "$dir" && timeout 5 grim "$@" "$file" && printf %s "$file"',
            "sh", root._folder, root._name].concat(root._target)
        stdout: StdioCollector {
            id: saved
        }
        onExited: exitCode => {
            root.shooting = false;
            // Suelto: wl-copy se queda vivo sirviendo el portapapeles, y no
            // debe morir si la shell se recarga.
            if (exitCode === 0)
                Quickshell.execDetached(["sh", "-c", 'wl-copy < "$1"', "sh", saved.text]);
        }
    }
}
