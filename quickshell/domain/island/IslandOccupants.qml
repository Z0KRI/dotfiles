pragma Singleton

// Reglas de la isla que valen para sus ocupantes.
//
// Como en el iPhone, qué sale en la isla no se elige: el volumen, el brillo,
// la batería, la música, los AirPods, el teclado y el iPhone salen siempre.
// Las notificaciones sí tienen reglas, en su propio dominio
// (NotificationSettings).

import QtQuick
import Quickshell
import qs.data.hyprland

Singleton {
    id: root

    // ¿hay una app en pantalla completa donde sale la isla (el monitor
    // enfocado)? La música es un ocupante permanente y ahí se calla: encima de
    // un vídeo o un juego sería una mancha fija. Una notificación de cuatro
    // segundos sí sale.
    readonly property bool fullscreen: HyprlandRepository.focusedHasFullscreen
}
