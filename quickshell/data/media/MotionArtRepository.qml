pragma Singleton

// REPOSITORIO: la carátula en movimiento de un disco (Album Motion de Apple
// Music). El trabajo lo hace motion-art.py, junto a este archivo: busca el
// disco en Apple Music, baja el video si tiene y lo deja en la caché. Aquí
// solo se le pregunta y se guarda la respuesta.
//
// `request(artista, disco)` pregunta por un disco. Mientras busca, `path`
// queda vacío; al terminar es el file:// del video, o "" si no tiene. Si
// llega otra pregunta mientras busca, se responde la última: la vieja ya no
// importa (cambiaste de canción).
//
// Qué discos se preguntan y cuándo se enseña es cosa del dominio
// (domain/media/MotionArt).

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/media/motion-art.py")

    // El disco del que es `path`, como "artista|disco".
    property string key: ""
    // El video de ese disco ("" si no tiene o todavía no se sabe).
    property string path: ""

    // La pregunta en curso y la que espera.
    property var current: null
    property var pending: null

    // Lo que ya se respondió en esta sesión: "artista|disco" → path ("" si
    // no tiene). La caché de disco ya evita volver a bajar; esto evita
    // hasta lanzar el script.
    property var known: ({})

    function request(artist: string, album: string): void {
        const k = artist + "|" + album;
        if (k === root.key)
            return;

        root.key = k;
        if (k in root.known) {
            root.path = root.known[k];
            root.pending = null;
            return;
        }

        root.path = "";
        if (artist === "" || album === "")
            return;

        const ask = { key: k, artist: artist, album: album };
        if (finder.running)
            root.pending = ask;
        else
            root.start(ask);
    }

    function start(ask): void {
        root.current = ask;
        finder.command = ["python3", root.script, ask.artist, ask.album];
        finder.running = true;
    }

    Process {
        id: finder

        stdout: StdioCollector {
            id: answer
        }

        onExited: code => {
            const ask = root.current;
            root.current = null;
            if (ask !== null) {
                const file = code === 0 ? answer.text.trim() : "";
                const url = file !== "" ? "file://" + file : "";

                // Un error (sin internet) no se recuerda: en la próxima
                // canción del disco se vuelve a intentar.
                if (code === 0) {
                    const known = Object.assign({}, root.known);
                    known[ask.key] = url;
                    root.known = known;
                }

                if (ask.key === root.key)
                    root.path = url;
            }

            if (root.pending !== null) {
                const next = root.pending;
                root.pending = null;
                root.start(next);
            }
        }
    }
}
