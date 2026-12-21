pragma Singleton

// DOMINIO: la carátula en movimiento, como el Album Motion de Apple Music.
//
// Las reglas:
//   - Solo para Spotify y Apple Music (la app, Cider o la web). Un video de
//     YouTube o un archivo en mpv no tienen disco en Apple Music.
//   - El video sale de Apple Music (data/media/MotionArtRepository). Si el
//     disco no tiene, `source` queda vacío y la isla deja la carátula fija.
//   - Se busca en cuanto cambia el disco, no al desplegar la isla: así,
//     cuando la despliegas, ya está listo. Es una consulta por disco (no
//     por canción), y lo que ya se bajó no se vuelve a bajar.
//   - Se ve solo con la isla desplegada (eso lo decide la vista: el video
//     vive en la vista abierta) y se mueve solo mientras suena la música.

import QtQuick
import Quickshell
import qs.data.media

Singleton {
    id: root

    // ¿Suena desde Spotify o Apple Music?
    readonly property bool eligible: Player.service === "spotify" || Player.service === "apple-music"

    // Lo que se pregunta: el artista y el disco de lo que suena.
    readonly property string artist: root.eligible && Player.hasTrack ? Player.artist : ""
    readonly property string album: root.eligible && Player.hasTrack ? Player.album : ""

    onArtistChanged: root.ask()
    onAlbumChanged: root.ask()
    Component.onCompleted: root.ask()

    // Juntas: al cambiar de canción el artista y el disco cambian casi a la
    // vez, y no hace falta preguntar por la mezcla de los dos.
    function ask(): void {
        asker.restart();
    }

    Timer {
        id: asker

        interval: 300
        onTriggered: MotionArtRepository.request(root.artist, root.album)
    }

    // El video del disco que suena, o "".
    readonly property string source: root.album !== ""
        && MotionArtRepository.key === root.artist + "|" + root.album
        ? MotionArtRepository.path : ""

    // El video se mueve mientras suena; en pausa se queda en su cuadro.
    readonly property bool playing: Player.isPlaying
}
