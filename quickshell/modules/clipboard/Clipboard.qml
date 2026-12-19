// La feature del portapapeles: un panel en la esquina de abajo a la derecha,
// pegado al marco, en el monitor enfocado. Si ahí está abierto el panel de
// notificaciones, se pega a la orilla de ese panel en vez de quedar debajo.
//
// Lleva el liquid glass del Centro de control, al revés: negro pegado al
// marco abajo y vidrio hacia arriba (ver DrawerWindow). En vivo si
// hyprglass está cargado; si no, sobre una foto del monitor.
//
// Por IPC (Super + Shift + V):
//   qs ipc call clipboard toggle|open|close

import QtQuick
import Quickshell
import Quickshell.Io

import qs.core.theme
import qs.core.components.templates
import qs.domain.clipboard
import qs.domain.desktop
import qs.domain.notifications

Scope {
    id: root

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

        bottomInset: drawer.frame
        rightInset: drawer.frame
                    + (NotificationCenter.openOnFocused ? drawer.ui.frame.notificationsWidth : 0)

        onDismissed: ClipboardControl.close()

        glass: true
        liveGlass: Glass.live && !Theme.glass.glassPreferPhoto

        // El monitor enfocado, para la foto del vidrio (la ventana no tiene
        // `screen` puesto: la abre el compositor donde está el foco).
        captureScreen: {
            const screens = Quickshell.screens;
            for (let i = 0; i < screens.length; ++i) {
                if (screens[i].name === BarVisibility.focusedScreenName)
                    return screens[i];
            }
            return screens.length > 0 ? screens[0] : null;
        }

        Loader {
            anchors.fill: parent
            active: drawer.present

            sourceComponent: ClipboardPanel {
                onDismissed: ClipboardControl.close()
            }
        }
    }
}
