// CASO DE USO: el nombre de la app activa en la barra (como el menú de la
// app en macOS).
// Reglas:
//   - Sin ventana: "Desktop".
//   - Algunas apps tienen un nombre corto fijo (la tabla de abajo; la clase se
//     ve con `hyprctl clients`).
//   - Las ventanas de tu shell (clase org.quickshell, como Ajustes del
//     Sistema) se llaman por su TÍTULO: si no, todas dirían "Quickshell".
//   - Las demás, el nombre de su .desktop; si no hay, la clase tal cual.

pragma Singleton

import Quickshell
import qs.data.hyprland
import qs.data.applications

Singleton {
    id: root

    readonly property string emptyName: "Desktop"

    // La clase de las ventanas de Quickshell.
    readonly property string shellAppId: "org.quickshell"

    readonly property var names: [
        [/^firefox$/, "Firefox"],
        [/^(zen|app\.zen_browser\.zen)$/, "Zen"],
        [/^google-chrome$/, "Chrome"],
        [/^com\.mitchellh\.ghostty$/, "Terminal"],
        [/^code-oss$/, "Code"],
        [/^org\.gnome\.Nautilus$/, "Files"],
        [/^font-manager$/, "Font Manager"],
    ]

    function isEmpty(screen) {
        return HyprlandRepository.activeAppIdFor(screen) === "";
    }

    // La dirección de la ventana activa de un monitor ("" sin ventana). Con
    // ella el menú de la app le pide a Hyprland el PID.
    function addressFor(screen): string {
        return String(HyprlandRepository.activeWindowFor(screen)?.address ?? "");
    }

    function nameFor(screen) {
        const appId = HyprlandRepository.activeAppIdFor(screen);

        if (appId === "")
            return root.emptyName;

        return root.nameOf(appId, HyprlandRepository.activeWindowFor(screen)?.title ?? "");
    }

    // El nombre corto de una app por su clase (y su título, para las de tu
    // shell). Lo usan la barra y Mission Control, para que una app se llame
    // igual en los dos lados.
    function nameOf(appId, title) {
        if (appId === root.shellAppId && title)
            return String(title);

        const rule = root.names.find(([pattern]) => pattern.test(appId));
        if (rule)
            return rule[1];

        return AppRepository.nameFor(appId) || appId;
    }
}