pragma Singleton

// DOMINIO: la letra sincronizada, como en Apple Music.
//
// Las reglas:
//   - Se busca para la música (no para un video), en cuanto cambia la
//     canción: así el botón de la letra ya sabe si hay cuando despliegas la
//     isla. La busca data/media/LyricsRepository en LRCLIB.
//   - Solo cuenta la letra SINCRONIZADA (con tiempos): sin tiempos no se
//     puede seguir la canción, y entonces no hay botón.
//   - Ver la letra o los controles lo eliges tú con el botón, y se recuerda
//     (PreferencesRepository.islandLyrics). Si la canción no tiene letra,
//     se ven los controles aunque lo hayas dejado en letra.
//   - El verso que toca sale del segundo exacto del reproductor, leído diez
//     veces por segundo, pero solo mientras alguien mira la letra
//     (`watch()` / `unwatch()`).

import QtQuick
import Quickshell
import qs.data.media
import qs.data.system

Singleton {
    id: root

    readonly property bool eligible: Player.hasTrack && Player.kind === "music"

    // La canción que se pregunta.
    readonly property string artist: root.eligible ? Player.artist : ""
    readonly property string title: root.eligible ? Player.title : ""
    readonly property string album: root.eligible ? Player.album : ""
    readonly property real length: root.eligible ? MediaRepository.length : 0

    onArtistChanged: asker.restart()
    onTitleChanged: asker.restart()
    onAlbumChanged: asker.restart()
    onLengthChanged: asker.restart()
    Component.onCompleted: asker.restart()

    // Título, artista, disco y duración cambian casi juntos al pasar de
    // canción: se pregunta una vez, cuando se calman.
    Timer {
        id: asker

        interval: 400
        onTriggered: LyricsRepository.request(root.artist, root.title, root.album, root.length)
    }

    // ── la letra ──────────────────────────────────────────────────
    readonly property var lines: root.eligible ? LyricsRepository.lines : []
    readonly property bool available: root.lines.length > 0

    // ── lo que eliges ─────────────────────────────────────────────
    readonly property bool enabled: PreferencesRepository.islandLyrics
    readonly property bool showing: root.enabled && root.available

    function toggle(): void {
        PreferencesRepository.islandLyrics = !PreferencesRepository.islandLyrics;
    }

    // ── el verso que toca ─────────────────────────────────────────
    property int watchers: 0

    function watch(): void {
        root.watchers++;
        root.tick();
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    // El segundo de la canción, fino.
    property real position: 0

    // Las letras de LRCLIB suelen ir un pelo tarde respecto a lo que se
    // oye; adelantarlas un poco se siente más justo (Apple también lo hace).
    readonly property real lead: 0.25

    // El verso que suena ahora (-1 antes del primero).
    readonly property int current: root.indexAt(root.position + root.lead)

    // Cuánto del verso actual ya pasó, de 0 a 1 (hasta que empieza el
    // siguiente). Para barrer la línea, como Apple.
    readonly property real progress: {
        if (root.current < 0)
            return 0;
        const start = root.lines[root.current].time;
        const end = root.current + 1 < root.lines.length ? root.lines[root.current + 1].time : root.length;
        return end > start ? Math.max(0, Math.min(1, (root.position + root.lead - start) / (end - start))) : 1;
    }

    // El último verso que ya empezó: búsqueda binaria (la lista va en orden).
    function indexAt(seconds: real): int {
        const list = root.lines;
        let low = 0;
        let high = list.length - 1;
        let found = -1;
        while (low <= high) {
            const mid = (low + high) >> 1;
            if (list[mid].time <= seconds) {
                found = mid;
                low = mid + 1;
            } else {
                high = mid - 1;
            }
        }
        return found;
    }

    function tick(): void {
        root.position = MediaRepository.livePosition();
    }

    Timer {
        interval: 100
        repeat: true
        running: root.watchers > 0 && root.available
        onTriggered: root.tick()
    }

    // Toca un verso: la canción salta a él.
    function seekTo(index: int): void {
        if (index < 0 || index >= root.lines.length || !MediaRepository.canSeek)
            return;
        MediaRepository.seek(root.lines[index].time);
        root.position = root.lines[index].time;
    }
}
