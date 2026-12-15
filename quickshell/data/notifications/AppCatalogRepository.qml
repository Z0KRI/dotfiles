pragma Singleton

// REPOSITORIO: el catálogo de apps que notifican, compartido entre tus
// computadoras.
//
// La diferencia con preferences.json: aquel vive en la carpeta de estado de
// cada computadora y no sale de ahí. Este archivo (apps.json, junto a este)
// vive DENTRO de los dotfiles, así que viaja con git: lo que una computadora
// guarda aquí, las demás lo reciben al actualizar.
//
// Solo guarda QUÉ apps existen ({ name, phone }), no si están encendidas:
// eso sigue siendo de cada computadora (preferences.json).
//
// La shell nunca escribe aquí por su cuenta, solo cuando tú lo pides
// (`save`, desde Ajustes). Si escribiera sola, tus dotfiles tendrían cambios
// sin guardar todo el tiempo y update.sh se negaría a actualizar.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // [{ name, phone }]
    property var apps: []

    function parse(text) {
        try {
            const list = JSON.parse(text).apps;
            return Array.isArray(list)
                ? list.filter(app => app && app.name)
                      .map(app => ({ name: String(app.name), phone: !!app.phone }))
                : [];
        } catch (error) {
            console.warn("apps.json no se pudo leer:", error);
            return [];
        }
    }

    // Una app por línea y siempre en el mismo orden: así dos computadoras que
    // agregan apps distintas casi nunca chocan en git, y el diff se lee.
    function format(list): string {
        const key = app => app.name.toLowerCase();
        const lines = list.slice()
            .sort((a, b) => key(a) < key(b) ? -1 : key(a) > key(b) ? 1 : 0)
            .map(app => "        { \"name\": " + JSON.stringify(app.name)
                        + ", \"phone\": " + (app.phone ? "true" : "false") + " }");

        return "{\n    \"apps\": [\n" + lines.join(",\n") + "\n    ]\n}\n";
    }

    function save(list): void {
        root.apps = list.map(app => ({ name: String(app.name), phone: !!app.phone }));
        file.setText(root.format(root.apps));
    }

    FileView {
        id: file

        // El mismo truco que UpdateRepository: shellPath puede traer file://.
        path: String(Quickshell.shellPath("data/notifications/apps.json")).replace(/^file:\/\//, "")
        watchChanges: true

        // Cambia al actualizar los dotfiles (o si lo editas a mano).
        onFileChanged: reload()
        onLoaded: root.apps = root.parse(file.text())
    }
}
