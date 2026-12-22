pragma Singleton

// DOMINIO: el indicador de Bloq Mayús de macOS Sonoma. Decide si se ve y
// dónde; lo dibuja modules/caps.
//
//   - Con Bloq Mayús activado y el cursor de texto de la ventana activa a
//     la vista (la app contesta por accesibilidad), va debajo de él y lo
//     sigue mientras escribes, como en macOS. Se queda hasta que lo apagas.
//   - Si la app no contesta (terminales, Electron…), sale junto al puntero
//     al activar Bloq Mayús y se va a los 2,5 s: el puntero no se puede
//     seguir sin estar preguntándole a Hyprland a cada rato.
//
// Todo en coordenadas del escritorio (las de Hyprland): cada monitor resta
// su posición.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.hyprland
import qs.data.input

Singleton {
    id: root

    readonly property bool engaged: CapsLockRepository.capsOn

    readonly property var caret: CapsLockRepository.caret
    readonly property var focusedWindow: HyprlandRepository.activeWindow()

    // El cursor de texto es de la ventana que tienes delante.
    readonly property bool atCaret: root.engaged && root.caret !== null && root.focusedWindow !== null
                                    && root.caret.pid === root.focusedWindow.pid

    // Recién activado, sin cursor de texto: junto al puntero un momento.
    property bool pointerMoment: false

    readonly property bool shown: root.engaged
                                  && (root.atCaret || (root.pointerMoment && CapsLockRepository.pointer !== null))

    // Dónde va la esquina de arriba a la izquierda de la pastilla.
    readonly property point anchor: {
        if (root.atCaret)
            return Qt.point(root.focusedWindow.x + root.caret.x,
                            root.focusedWindow.y + root.caret.y + root.caret.h + Theme.capsLock.below);
        const p = CapsLockRepository.pointer;
        if (p)
            return Qt.point(p.x + Theme.capsLock.pointerOffsetX, p.y + Theme.capsLock.pointerOffsetY);
        return Qt.point(0, 0);
    }

    onEngagedChanged: {
        if (!root.engaged) {
            root.pointerMoment = false;
            return;
        }
        // Al activarlo: la posición de la ventana al día (Hyprland no avisa
        // si se movió) y dónde está el puntero, por si no hay cursor de texto.
        HyprlandRepository.refreshWindows();
        CapsLockRepository.askPointer();
        root.pointerMoment = true;
        pointerTimer.restart();
    }

    Timer {
        id: pointerTimer

        interval: Theme.capsLock.pointerDuration
        onTriggered: root.pointerMoment = false
    }
}
