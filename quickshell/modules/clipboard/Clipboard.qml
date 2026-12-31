// La feature del portapapeles: un panel en la esquina de abajo a la derecha,
// pegado al marco, en el monitor enfocado. Si ahí está abierto el panel de
// notificaciones, se pega a la orilla de ese panel en vez de quedar debajo.
//
// Lleva el liquid glass del Centro de control, al revés: negro pegado al
// marco abajo y vidrio hacia arriba (ver DrawerWindow). En vivo si
// hyprglass está cargado; si no, sobre una foto del monitor.
//
// Super + Shift + V llega directo de Hyprland, por el GlobalShortcut
// `clipboard`. El IPC queda para scripts y la terminal:
//   qs ipc call clipboard toggle|open|close

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

import qs.core.theme
import qs.core.components.templates
import qs.domain.clipboard
import qs.domain.desktop

Scope {
    id: root

    // El atajo de teclado llega por aquí, directo de Hyprland
    // (hl.dsp.global en hypr/theme/config/keybindings.lua), sin arrancar
    // `qs ipc call`: ese programa tarda 55-80 ms en una máquina modesta, y
    // era tiempo muerto antes de cada apertura. El IPC de abajo sigue para
    // scripts y la terminal.
    GlobalShortcut {
        name: "clipboard"
        description: "Abrir o cerrar el portapapeles"
        onPressed: ClipboardControl.toggle()
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            ClipboardControl.toggle();
        }
        function open(): void {
            ClipboardControl.open();
        }
        function close(): void {
            ClipboardControl.close();
        }
    }

    DrawerWindow {
        id: drawer

        // Sale en el monitor enfocado: sus medidas son las de ese monitor.
        ui: Theme.metricsFor(BarVisibility.focusedScreenName)

        namespace: "z0-clipboard"
        attach: "corner"
        open: ClipboardControl.shown

        bodyWidth: drawer.ui.frame.clipboardWidth
        bodyHeight: drawer.ui.frame.clipboardHeight

        readonly property real frame: BarVisibility.focusedFramed ? drawer.ui.frame.thickness : 0

        // Siempre en la esquina, pegado al marco. (Antes se corría a la
        // izquierda cuando el borde derecho engordaba con las notificaciones;
        // ahora ellas flotan y le dejan sitio a él: ver BarFrame.)
        bottomInset: drawer.frame
        rightInset: drawer.frame

        onDismissed: ClipboardControl.close()

        glass: true
        liveGlass: Glass.live && !Theme.glass.glassPreferPhoto

        // El monitor enfocado, para la foto del vidrio (la ventana no tiene
        // `screen` puesto: la abre el compositor donde está el foco).
        captureScreen: BarVisibility.focusedScreen

        Loader {
            anchors.fill: parent
            active: drawer.present

            sourceComponent: ClipboardPanel {
                onDismissed: ClipboardControl.close()
            }
        }
    }
}
