pragma Singleton

// ¿Quién dibuja el liquid glass de la shell?
//
//   live: true   el compositor (plugin hyprglass), en vivo, debajo de la
//                shell; la shell solo pone el degradado de negro encima.
//   live: false  la propia shell, sobre una foto de la pantalla tomada al
//                abrir el cajón (atoms/LiquidGlass.qml). No se mueve.

import QtQuick
import Quickshell
import qs.data.hyprland

Singleton {
    readonly property bool live: HyprglassRepository.loaded
}
