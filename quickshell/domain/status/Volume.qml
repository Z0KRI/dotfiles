pragma Singleton

// La REGLA del volumen, no el dato. El repositorio da 0.0–1.0; aquí se decide
// que el usuario piensa en porcentajes, qué glifo le toca a cada tramo y cómo
// se escribe el silencio.
//
// La UI se enlaza aquí y nunca a Pipewire.

import QtQuick
import Quickshell
import qs.data.audio

Singleton {
    id: root

    readonly property bool muted: AudioRepository.muted
    readonly property int percent: Math.round(AudioRepository.volume * 100)

    // Glifos de SF Symbols (Theme.systemIcons.volume), para dibujar con
    // Theme.font.icon como el resto de la shell.
    readonly property string icon: {
        if (root.muted || root.percent === 0)
            return Theme.systemIcons.volume.muted
        if (root.percent < 50)
            return Theme.systemIcons.volume.low
        return Theme.systemIcons.volume.high
    }

    readonly property string label: root.muted
        ? "Silenciado"
        : root.percent + "%"

    signal changed()

    Connections {
        target: AudioRepository

        function onChanged() { root.changed() }
    }
}