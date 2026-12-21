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
// Mientras arrastras una esquina, la shell ya sabe dónde está la ventana
// (es ella quien la mueve): el sondeo se pausa para no pisarla.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.data.hyprland

Singleton {
    id: root

    // Lo pone modules/resize mientras arrastras una esquina.
    property bool dragging: false

    readonly property int pollInterval: 400

    // ¿Hay alguna flotante, en cualquier monitor?
    readonly property bool any: Hyprland.toplevels.values.some(t => t?.lastIpcObject?.floating === true)

    // Las de un monitor, con su caja en coordenadas de esa pantalla.
    function windowsOn(screen) {
        return HyprlandRepository.floatingWindowsOn(screen);
    }

    function resize(address, dx, dy, width, height): void {
        HyprlandRepository.resizeWindow(address, dx, dy, width, height);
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

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (root.refreshOn.indexOf(event.name) >= 0)
                soon.restart();
        }
    }

    // Juntar una ráfaga de eventos en una sola lectura.
    Timer {
        id: soon

        interval: 60
        onTriggered: root.refresh()
    }

    Timer {
        interval: root.pollInterval
        repeat: true
        running: root.any && !root.dragging
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
