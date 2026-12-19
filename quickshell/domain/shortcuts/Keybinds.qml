pragma Singleton

// CASO DE USO: los atajos que tienes, agrupados y filtrados. Agrupa lo que trae el repositorio por las
// secciones que escribiste en tu configuración, y filtra con lo que escribes.
//
// La búsqueda mira las TRES cosas a la vez: la tecla, lo que hace y la
// sección. Así "super v" encuentra el portapapeles, "capt" las capturas y
// "window" toda la sección de ventanas, sin que tengas que acordarte de por
// cuál de las tres se busca.
//
// El resultado sale como una lista plana con encabezados intercalados, y no
// como una lista de grupos, porque así la pinta un solo ListView: un modelo
// de modelos necesita un Repeater por grupo, y cada uno con su altura.
//
//   [ {kind:"header", title:"SPOTLIGHT"}, {kind:"bind", ...}, {kind:"bind"...} ]
//
// Se llama Keybinds y no Shortcuts porque en modules/shortcuts/ vive un
// Shortcuts.qml —la feature—, y en QML un archivo hermano TAPA a un nombre
// importado: dentro del panel, `Shortcuts` sería la ventana, no esto.

import QtQuick
import Quickshell
import qs.data.hyprland

Singleton {
    id: root

    property string query: ""

    readonly property bool ready: KeybindRepository.ready
    readonly property string error: KeybindRepository.error

    readonly property int total: KeybindRepository.all.length

    // Los que pasan el filtro, todavía sin encabezados.
    readonly property var matches: {
        const all = KeybindRepository.all;
        const needle = root.query.trim().toLowerCase();

        if (needle === "")
            return all;

        // Cada palabra por separado, y tienen que estar TODAS: "super v" no
        // es la cadena "super v", son "super" y "v" en el mismo atajo.
        const words = needle.split(/\s+/).filter(w => w.length > 0);

        return all.filter(bind => {
            const haystack = (bind.teclas.join(" ") + " "
                              + bind.accion + " "
                              + bind.detalle + " "
                              + bind.seccion).toLowerCase();

            return words.every(word => haystack.indexOf(word) >= 0);
        });
    }

    readonly property int count: root.matches.length

    // Con los encabezados puestos, listo para pintar.
    readonly property var entries: {
        const out = [];
        let section = null;

        const list = root.matches;

        for (let i = 0; i < list.length; ++i) {
            const bind = list[i];

            if (bind.seccion !== section) {
                section = bind.seccion;
                out.push({ kind: "header", title: section });
            }

            out.push({
                kind: "bind",
                keys: bind.teclas,
                action: bind.accion,
                detail: bind.detalle,
                section: bind.seccion
            });
        }

        return out;
    }

    function search(text): void {
        root.query = String(text || "");
    }

    function clear(): void {
        root.query = "";
    }
}
