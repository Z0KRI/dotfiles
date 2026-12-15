// CASO DE USO: la apariencia (modo claro/oscuro, color de acento y el
// tamaño de la shell).
// Reglas:
//   - Tres modos: claro, oscuro y automático. Automático es oscuro de
//     7 p.m. a 7 a.m.
//   - El modo cambia tu shell (Theme.isDark) y también las apps (color-scheme).
//   - El botón del Centro de control alterna claro/oscuro y apaga el
//     automático: si lo tocas, es porque quieres ese modo ahora.
//   - Tamaño: Automático (cada pantalla según su ancho, lo de siempre) o uno
//     fijo para todas. Los cuatro fijos son los breakpoints de escritorio
//     (xl, 2xl, 3xl, 4xl), con nombres de persona. Lo que no se conozca (un
//     JSON editado a mano) cuenta como Automático.
//   - Se recuerda entre reinicios.
//   - El tema solo pinta: quien decide es esta regla.

pragma Singleton

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.system
import qs.data.time

Singleton {
    id: root

    readonly property var modes: ["light", "dark", "auto"]
    readonly property var accentIds: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]

    readonly property int nightStarts: 19
    readonly property int nightEnds: 7

    readonly property string mode: {
        if (PreferencesRepository.autoAppearance)
            return "auto";
        return PreferencesRepository.dark ? "dark" : "light";
    }

    readonly property bool night: {
        const hour = ClockRepository.now.getHours();
        return hour >= root.nightStarts || hour < root.nightEnds;
    }

    readonly property bool dark: root.mode === "auto" ? root.night : PreferencesRepository.dark

    // Un acento desconocido (un JSON editado a mano) cae en azul.
    readonly property string accent: root.accentIds.indexOf(PreferencesRepository.accent) >= 0
        ? PreferencesRepository.accent
        : "blue"

    // De más chico a más grande. `id` es el breakpoint (ver Theme.breakpoints).
    readonly property var sizes: [
        { id: "xl", label: "Pequeño" },
        { id: "2xl", label: "Mediano" },
        { id: "3xl", label: "Grande" },
        { id: "4xl", label: "Muy grande" }
    ]

    readonly property string size: root.sizes.some(s => s.id === PreferencesRepository.shellSize)
        ? PreferencesRepository.shellSize
        : "auto"

    // El tamaño que le da Automático a una pantalla de `width` px. Las muy
    // angostas (menos de 1280, breakpoints "lg" y menores) cuentan como
    // Pequeño: es el más chico que se ofrece.
    function autoSizeFor(width: real): string {
        const breakpoint = Theme.autoBreakpoint(width);
        const order = Theme.breakpointOrder;
        return order.indexOf(breakpoint) < order.indexOf("xl") ? "xl" : breakpoint;
    }

    function sizeLabel(id: string): string {
        return root.sizes.find(s => s.id === id)?.label ?? "";
    }

    function setMode(mode): void {
        if (root.modes.indexOf(mode) < 0)
            return;

        PreferencesRepository.autoAppearance = mode === "auto";
        if (mode !== "auto")
            PreferencesRepository.dark = mode === "dark";
    }

    function toggle(): void {
        root.setMode(root.dark ? "light" : "dark");
    }

    function setAccent(id): void {
        if (root.accentIds.indexOf(id) >= 0)
            PreferencesRepository.accent = id;
    }

    // "auto" o uno de `sizes`.
    function setSize(id: string): void {
        if (id === "auto" || root.sizes.some(s => s.id === id))
            PreferencesRepository.shellSize = id;
    }

    function applyMode(): void {
        Theme.isDark = root.dark;
        ColorSchemeRepository.setDark(root.dark);
    }

    onDarkChanged: root.applyMode()
    onAccentChanged: Theme.accentName = root.accent
    onSizeChanged: Theme.sizeOverride = root.size === "auto" ? "" : root.size

    Component.onCompleted: {
        root.applyMode();
        Theme.accentName = root.accent;
        Theme.sizeOverride = root.size === "auto" ? "" : root.size;
    }
}
