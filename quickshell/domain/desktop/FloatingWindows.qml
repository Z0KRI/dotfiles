// DOMINIO: las ventanas flotantes que se pueden redimensionar desde sus
// esquinas (modules/resize).
//
// Lo difícil no es redimensionar, es SABER DÓNDE ESTÁN: Hyprland no avisa
// cuando una ventana flotante se mueve (con SUPER + arrastrar) o cuando la
// app cambia de tamaño sola. Así que:
//
//   - con los eventos que sí manda (abrir, cerrar, flotar, cambiar de
//     escritorio, pantalla completa…) se relee al momento;
//   - y mientras haya alguna flotante, se relee cada `pollInterval` ms por si
//     se movió. Sin flotantes, nada de sondeo.
//
// Lo comprobado (Hyprland 0.57): no hay evento de "se movió" ni por el
// socket2 ni en la config Lua (hl.on), y refreshToplevels() sí actualiza
// lastIpcObject de todas. Con el sondeo, una esquina tarda como mucho
// `pollInterval` en alcanzar a la ventana.
//
// El sondeo NO se pausa mientras arrastras una esquina: la ventana que
// mueves se dibuja con la caja que lleva la shell (WindowResize.geometryOf),
// así que releer no la pisa. Antes se pausaba con una bandera, y si un
// arrastre no terminaba bien (sin `released`), la bandera se quedaba puesta
// y las esquinas dejaban de seguir a las ventanas.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.data.hyprland

Singleton {
    id: root

    readonly property int pollInterval: 400

    // ¿Hay alguna flotante A LA VISTA? Solo esas tienen esquinas que seguir:
    // las de un escritorio que se ve ahora (o fijadas) y que no están en
    // pantalla completa. Antes bastaba con que existiera una en cualquier
    // escritorio, y el sondeo de abajo corría todo el día por una ventana que
    // ni se veía.
    readonly property bool any: {
        const shown = Hyprland.monitors.values.map(m => m?.activeWorkspace?.id);
        return Hyprland.toplevels.values.some(t => {
            const ipc = t?.lastIpcObject;
            if (!ipc || ipc.floating !== true || ipc.fullscreen || ipc.hidden || ipc.mapped === false)
                return false;
            return ipc.pinned === true || shown.indexOf(ipc.workspace?.id) >= 0;
        });
    }

    // Las de un monitor, con su caja en coordenadas de esa pantalla.
    function windowsOn(screen) {
        return HyprlandRepository.floatingWindowsOn(screen);
    }

    // Darle a la ventana el tamaño de `box` (en coordenadas de `screen`); la
    // esquina contraria a la que agarraste se queda donde dice `box`
    // (growsRight / growsDown: qué esquina es). `first`: el primer paso de un
    // arrastre (se olvida el mínimo de la app que se aprendió antes).
    function resize(screen, address, box, growsRight, growsDown, first): void {
        HyprlandRepository.resizeWindow(screen, address, box, growsRight, growsDown, first);
    }

    // Al soltar: la esquina contraria otra vez a su sitio, por si la app
    // ajustó el tamaño después del último paso (su mínimo).
    function keepCorner(screen, address, box, growsRight, growsDown): void {
        HyprlandRepository.keepCorner(screen, address, box, growsRight, growsDown);
    }

    function refresh(): void {
        HyprlandRepository.refreshWindows();
    }

    // Los eventos de Hyprland (los del socket2) que mueven, crean o esconden
    // ventanas.
    readonly property var refreshOn: [
        "openwindow", "closewindow", "movewindowv2", "changefloatingmode",
        "activewindowv2", "workspacev2", "focusedmonv2", "fullscreen", "pin"
    ]
    // "windowtitlev2" no: un título que cambia no mueve la ventana, y hay
    // apps que lo cambian cada segundo (una terminal con un programa dentro).

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (root.refreshOn.indexOf(event.name) >= 0) {
                soon.restart();
                // Las reglas de float_rules.lua acomodan la ventana justo
                // DESPUÉS de estos eventos: otra lectura cuando terminan.
                later.restart();
            }
        }
    }

    // Juntar una ráfaga de eventos en una sola lectura.
    Timer {
        id: soon

        interval: 60
        onTriggered: root.refresh()
    }

    Timer {
        id: later

        interval: 450
        onTriggered: root.refresh()
    }

    Timer {
        interval: root.pollInterval
        repeat: true
        running: root.any
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
