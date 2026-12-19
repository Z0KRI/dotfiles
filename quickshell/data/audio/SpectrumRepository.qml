pragma Singleton

// REPOSITORIO: el espectro de lo que suena, con cava.
//
// cava escucha la salida de audio (el "monitor" de Pipewire: lo mismo que
// oyes) y la parte en bandas, de graves a agudos. Aquí se corre en modo
// "raw": en vez de dibujar en la terminal escribe una línea por cuadro con
// la altura de cada banda, de 0 a 100, separadas por ";":
//
//   12;45;80;63;30;9;
//
// Este repositorio solo lee esas líneas y las deja en `levels` (de 0 a 1).
// Quién lo enciende y cuándo es cosa de domain/media/Visualizer: cava gasta
// CPU, así que solo corre mientras alguien lo mira y algo suena.
//
// La config se escribe al arrancar en $XDG_RUNTIME_DIR (es temporal y
// tuya) y cava la lee de ahí. No toca tu ~/.config/cava.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Cuántas barras. Las mismas que dibuja la isla plegada.
    readonly property int bars: 6

    // ¿Está cava instalado? Mientras no se sabe, no.
    property bool available: false

    // cava arrancó y se cerró solo (sin Pipewire, por ejemplo). No se
    // reintenta hasta reiniciar la shell: la isla vuelve a sus barras de
    // adorno.
    property bool failed: false

    // Lo enciende el dominio.
    property bool running: false

    // La altura de cada banda, de 0 a 1. Vacío mientras no corre.
    property var levels: []

    readonly property bool active: reader.running

    // La config de cava. Lo que importa:
    //   framerate 30     la isla no necesita más, y es la mitad de CPU
    //   autosens         cava ajusta solo la escala: con el volumen bajo
    //                    también se mueve
    //   channels mono    una sola fila de barras (no izquierda y derecha)
    //   noise_reduction  suavizado entre cuadros: sin él tiembla
    readonly property string config: [
        "[general]",
        "framerate = 30",
        "bars = " + root.bars,
        "autosens = 1",
        "lower_cutoff_freq = 50",
        "higher_cutoff_freq = 10000",
        "[input]",
        "method = pipewire",
        "source = auto",
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        "ascii_max_range = 100",
        "bar_delimiter = 59",
        "frame_delimiter = 10",
        "channels = mono",
        "mono_option = average",
        "[smoothing]",
        "noise_reduction = 66",
        ""
    ].join("\n")

    Process {
        id: probe

        command: ["sh", "-c", "command -v cava"]
        running: true

        onExited: code => root.available = code === 0
    }

    Process {
        id: reader

        running: root.running && root.available && !root.failed

        // sh escribe la config y se convierte en cava (exec): al apagarlo,
        // Quickshell cierra cava directo y no queda nada corriendo.
        command: ["sh", "-c",
            "f=\"${XDG_RUNTIME_DIR:-/tmp}/z0-cava.conf\"; printf '%s' \"$1\" > \"$f\" && exec cava -p \"$f\"",
            "sh", root.config]

        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                const values = [];
                for (let i = 0; i < parts.length; ++i) {
                    if (parts[i] === "")
                        continue;
                    const value = Number(parts[i]);
                    values.push(isNaN(value) ? 0 : Math.max(0, Math.min(1, value / 100)));
                }
                if (values.length > 0)
                    root.levels = values;
            }
        }

        onRunningChanged: {
            if (!reader.running)
                root.levels = [];
        }

        // Se cerró mientras debía seguir: algo le falta (Pipewire, permisos).
        onExited: code => {
            if (root.running && root.available && code !== 0) {
                console.warn("cava se cerró (código " + code + "): la isla usa sus barras de adorno");
                root.failed = true;
            }
        }
    }
}
