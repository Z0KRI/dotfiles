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
//
// Y el interruptor (Ajustes › Apariencia › Liquid Glass): `wanted`. Vive en
// hypr/hosts/glass.lua, que hosts/init.lua carga al final: un solo archivo
// que leen los tres (Hyprland, para no poner vidrio bajo las capas; la shell,
// aquí; y ./install.sh, que lo crea apagado en equipos modestos). Sin el
// archivo, encendido. Al cambiarlo se reescribe y se le avisa a Hyprland con
// un eval, sin recargar la config.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property bool loaded: false

    // ¿Quieres Liquid Glass? (ver arriba). Solo lo cambia setWanted().
    property bool wanted: true

    readonly property string hyprDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hypr"
    readonly property string switchPath: root.hyprDir + "/hosts/glass.lua"

    // La misma guarda que theme/config/glass.lua: sin el plugin, no hace nada.
    function switchCode(on: bool): string {
        return "if hl.plugin and hl.plugin.hyprglass then "
             + "hl.plugin.hyprglass.config({ layers = { enabled = " + (on ? "true" : "false") + " } }) end";
    }

    // El mismo texto que escribe ./install.sh (write_glass_switch).
    function switchText(on: bool): string {
        return [
            "-- hypr/hosts/glass.lua",
            "--",
            "-- Liquid Glass encendido o apagado. Lo escribe tu shell (Ajustes ›",
            "-- Apariencia › Liquid Glass) y, la primera vez, ./install.sh: apagado en",
            "-- equipos modestos. No lo edites a mano; para volver a lo de fábrica",
            "-- (encendido), bórralo.",
            "",
            "local liquid_glass = " + (on ? "true" : "false"),
            "",
            "if hl.plugin and hl.plugin.hyprglass then",
            "    hl.plugin.hyprglass.config({ layers = { enabled = liquid_glass } })",
            "end",
            ""
        ].join("\n");
    }

    // Lo que dice el archivo. Si cambió por fuera (./install.sh, o lo
    // borraste), Hyprland todavía no lo sabe: se le avisa.
    function adopt(on: bool): void {
        if (on === root.wanted)
            return;

        root.wanted = on;
        switcher.code = root.switchCode(on);
        switcher.running = true;
    }

    function setWanted(on: bool): void {
        if (on === root.wanted)
            return;

        root.wanted = on;
        switchFile.setText(root.switchText(on));
        switcher.code = root.switchCode(on);
        switcher.running = true;
    }

    // Se lee antes de pintar nada (blockLoading): si no, un equipo con el
    // vidrio apagado arrancaría un instante con vidrio.
    FileView {
        id: switchFile

        path: root.switchPath
        blockLoading: true
        printErrors: false
        watchChanges: true

        onFileChanged: reload()
        onLoaded: root.adopt(!/liquid_glass\s*=\s*false/.test(switchFile.text()))
        onLoadFailed: root.adopt(true)
    }

    Process {
        id: switcher

        property string code: ""

        command: ["hyprctl", "eval", switcher.code]
    }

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
