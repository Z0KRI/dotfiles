pragma Singleton

// REPOSITORIO: la letra sincronizada de lo que suena. El trabajo lo hace
// lyrics.py, junto a este archivo (busca en LRCLIB y guarda en la caché);
// aquí solo se le pregunta y se guarda la respuesta.
//
// `request(artista, canción, disco, segundos)` pregunta por una canción.
// Mientras busca, `lines` queda vacío; al terminar es la lista de versos
// [{ time: 12.3, text: "…" }, …], vacía si no tiene. Como en
// MotionArtRepository, si llega otra pregunta mientras busca se responde la
// última.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("data/media/lyrics.py")

    // La canción de la que es `lines`.
    property string key: ""
    property var lines: []
    // Todavía buscando la de `key`.
    readonly property bool loading: root.current !== null && root.current.key === root.key

    property var current: null
    property var pending: null

    // Lo que ya se respondió en esta sesión: clave → líneas.
    property var known: ({})

    function request(artist: string, title: string, album: string, seconds: real): void {
        const k = [artist, title, album, Math.round(seconds)].join("|");
        if (k === root.key)
            return;

        root.key = k;
        if (k in root.known) {
            root.lines = root.known[k];
            root.pending = null;
            return;
        }

        root.lines = [];
        if (artist === "" || title === "")
            return;

        const ask = { key: k, args: [artist, title, album, String(Math.round(seconds))] };
        if (finder.running)
            root.pending = ask;
        else
            root.start(ask);
    }

    function start(ask): void {
        root.current = ask;
        finder.command = ["python3", root.script].concat(ask.args);
        finder.running = true;
    }

    function parse(text) {
        try {
            const data = JSON.parse(text);
            return (data.lines || []).map(line => ({ time: Number(line[0]), text: String(line[1]) }));
        } catch (error) {
            return null;
        }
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
                const lines = code === 0 ? root.parse(answer.text) : null;

                // Un error (sin internet) no se recuerda: se vuelve a intentar
                // la próxima vez que suene.
                if (lines !== null) {
                    const known = Object.assign({}, root.known);
                    known[ask.key] = lines;
                    root.known = known;
                }

                if (ask.key === root.key)
                    root.lines = lines ?? [];
            }

            if (root.pending !== null) {
                const next = root.pending;
                root.pending = null;
                root.start(next);
            }
        }
    }
}
