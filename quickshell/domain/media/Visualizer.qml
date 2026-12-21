pragma Singleton

// DOMINIO: el visualizador de lo que suena, como el de la Dynamic Island.
//
// Dos cosas:
//
//  - `levels`: las barras de verdad, del espectro del audio (cava, ver
//    data/audio/SpectrumRepository). Solo corre mientras alguien las mira
//    (`watch()` / `unwatch()`, como la posición del reproductor) Y algo
//    suena: en pausa o con la isla escondida no gasta nada. Sin cava, `live`
//    es falso y la vista pone sus barras de adorno.
//
//  - `tint`: el color de las barras, sacado de la carátula. El iPhone las
//    pinta con el color de la portada (rosa, verde, rojo…), y eso hace
//    aquí: ColorQuantizer saca los colores que más hay y se queda con el
//    tono que más pesa (ver pick). Como van sobre el negro de la isla, se
//    aclaran un poco; si la portada es gris (o no hay), blanco, como antes.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.audio

Singleton {
    id: root

    // ── las barras ────────────────────────────────────────────────
    property int watchers: 0

    readonly property bool wanted: root.watchers > 0 && Player.isPlaying

    // ¿Hay barras de verdad? (cava instalado y funcionando.)
    readonly property bool live: SpectrumRepository.available && !SpectrumRepository.failed

    readonly property int count: SpectrumRepository.bars
    readonly property var levels: SpectrumRepository.levels

    function watch(): void {
        root.watchers++;
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    Binding {
        target: SpectrumRepository
        property: "running"
        value: root.wanted
    }

    // ── el color ──────────────────────────────────────────────────

    // Ocho colores (2³) de la carátula, reducida a 64 px: es rápido y
    // alcanza para saber de qué color es.
    ColorQuantizer {
        id: quantizer

        source: Player.artUrl
        depth: 3
        rescaleSize: 64
    }

    readonly property color tint: root.pick(quantizer.colors, Player.artUrl)

    // El color de la portada, no el de un detalle. Los ocho colores del
    // cuantizador valen lo mismo (cada uno es 1/8 de los píxeles), así que se
    // juntan por tono (±30°) y gana el grupo con más color en total: en una
    // portada verde con una esquina roja gana el verde, aunque el rojo sea
    // más vivo. Del grupo ganador se toma el más vivo.
    //
    // Los grises, el negro y el blanco no cuentan. Si la portada es casi
    // toda gris (o no hay), las barras van en blanco, como antes.
    function pick(colors, art): color {
        const fallback = Theme.island.fg;
        if (!art || !colors || colors.length === 0)
            return fallback;

        // Cuánto color aporta uno: saturado y que no sea casi negro.
        const weight = c => c.hsvSaturation * (0.3 + 0.7 * c.hsvValue);
        const chromatic = [];
        for (let i = 0; i < colors.length; ++i) {
            const c = colors[i];
            if (c.hsvSaturation >= 0.15 && c.hsvValue >= 0.12 && c.hsvHue >= 0)
                chromatic.push(c);
        }
        if (chromatic.length === 0)
            return fallback;

        const near = (a, b) => {
            const d = Math.abs(a.hsvHue - b.hsvHue);
            return Math.min(d, 1 - d) <= 30 / 360;
        };

        let best = null;
        let bestScore = 0;
        for (let i = 0; i < chromatic.length; ++i) {
            let score = 0;
            let vivid = chromatic[i];
            for (let k = 0; k < chromatic.length; ++k) {
                if (!near(chromatic[i], chromatic[k]))
                    continue;
                score += weight(chromatic[k]);
                if (chromatic[k].hsvSaturation * chromatic[k].hsvValue
                        > vivid.hsvSaturation * vivid.hsvValue)
                    vivid = chromatic[k];
            }
            if (score > bestScore) {
                best = vivid;
                bestScore = score;
            }
        }

        if (best === null || bestScore < 0.15)
            return fallback;

        // Sobre el negro de la isla: claro y un poco pastel, como en el
        // iPhone (brillo al menos 0.75, saturación a lo más 0.6).
        const value = Math.max(best.hsvValue, 0.75);
        const saturation = Math.min(best.hsvSaturation, 0.6);
        return Qt.hsva(best.hsvHue, saturation, value, 1);
    }
}
