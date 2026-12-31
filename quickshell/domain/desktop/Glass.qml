pragma Singleton

// ¿Quién dibuja el liquid glass de la shell?
//
//   enabled: false  nadie: Liquid Glass está apagado (Ajustes › Apariencia)
//                   y los paneles van en negro entero (Theme.solidPanels).
//                   Es lo más ligero; ./install.sh lo deja así en equipos
//                   modestos.
//   live: true      el compositor (plugin hyprglass), en vivo, debajo de la
//                   shell; la shell solo pone el degradado de negro encima.
//   live: false     (con enabled) la propia shell, sobre una foto de la
//                   pantalla tomada al abrir el cajón (atoms/LiquidGlass.qml).
//                   No se mueve.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland

Singleton {
    id: root

    readonly property bool enabled: HyprglassRepository.wanted
    readonly property bool live: root.enabled && HyprglassRepository.loaded

    function setEnabled(on: bool): void {
        HyprglassRepository.setWanted(on);
    }

    // El tema solo pinta: se le avisa, como Appearance con isDark.
    Binding {
        target: Theme
        property: "solidPanels"
        value: !root.enabled
    }
}
