pragma Singleton

// REPOSITORIO: ¿está cargado el plugin hyprglass en Hyprland?
//
// Con hyprglass el liquid glass lo dibuja el compositor, en vivo, debajo de
// la shell (ver hypr/theme/config/glass.lua). Sin él, la shell lo dibuja
// sola sobre una foto de la pantalla. Este repositorio solo responde la
// pregunta; quién decide qué hacer con la respuesta es domain/desktop/Glass.
//
// Se pregunta con `hyprctl plugin list` al arrancar, cada vez que Hyprland
// recarga la config y, además, cada rato:
//
//   - Mientras NO lo ve, cada 5 s. Al iniciar sesión, Hyprland lanza a la vez
//     `hyprpm reload -n && hyprctl reload` y `qs` (hypr/hyprland.lua): si la
//     shell preguntaba antes de que el plugin cargara, y el aviso de la
//     recarga llegaba antes de que ella escuchara, se quedaba con "no está"
//     toda la sesión (el vidrio con foto, congelado).
//   - Cuando ya lo ve, cada minuto, por si se descarga (hyprpm disable).

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property bool loaded: false

    function refresh(): void {
        if (!reader.running)
            reader.running = true;
    }

    Component.onCompleted: root.refresh()

    Process {
        id: reader

        command: ["hyprctl", "plugin", "list"]

        // La salida es texto ("Plugin hyprglass by ..."); basta con buscar
        // el nombre. Sin plugins dice "no plugins loaded".
        stdout: StdioCollector {
            onStreamFinished: root.loaded = this.text.toLowerCase().indexOf("hyprglass") >= 0
        }
    }

    // Volver a preguntar cada rato (ver arriba). Es un proceso de nada.
    Timer {
        interval: root.loaded ? 60000 : 5000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    // Tras una recarga el plugin tarda un momento en registrarse.
    Timer {
        id: refreshLater
        interval: 800
        onTriggered: root.refresh()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                refreshLater.restart();
        }
    }
}
