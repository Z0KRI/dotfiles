// Lo que tapa UN monitor mientras la pantalla está bloqueada. WlSessionLock
// (en Lock.qml) crea uno por monitor, también si conectas otro estando
// bloqueada.
//
// El compositor le da el teclado entero: mientras exista, ningún atajo de
// Hyprland llega a las ventanas (solo los binds marcados `locked`, como el
// volumen y la música).

import QtQuick
import Quickshell.Wayland

WlSessionLockSurface {
    id: root

    // Negro, nunca transparente: lo que quede sin pintar no debe dejar ver
    // nada de atrás.
    color: "black"

    LockContent {
        anchors.fill: parent
    }
}
