// La feature de Mission Control: un cajón de tarjetas que sale del borde de
// abajo, al centro, con un escritorio por tarjeta. La pantalla de atrás se
// oscurece un poco mientras está abierto.
//
// Lleva el liquid glass de Spotlight: negro pegado al marco abajo y vidrio
// hacia arriba (ver DrawerWindow), oscurecido igual que lo de atrás.
//
// Por IPC (F3 en el teclado Apple, CTRL + ↑ en cualquiera):
//   qs ipc call mission toggle|open|close

import QtQuick
import Quickshell
import Quickshell.Io

import qs.core.theme
import qs.core.components.templates
import qs.domain.desktop

Scope {
    id: root

    IpcHandler {
        target: "mission"

        function toggle(): void {
            MissionControl.toggle();
        }
        function open(): void {
            MissionControl.open();
        }
        function close(): void {
            MissionControl.close();
        }
    }

    DrawerWindow {
        id: drawer

        // Sale en el monitor enfocado: sus medidas son las de ese monitor.
        ui: Theme.metricsFor(BarVisibility.focusedScreenName)

        namespace: "z0-mission"
        attach: "bottom"
        open: MissionControl.shown
        dim: Theme.frame.missionDim

        // A la medida de los escritorios que haya, hasta un máximo (deckCards).
        // Con más, deja de crecer y la fila se desplaza de lado (ver MissionPanel).
        bodyWidth: drawer.ui.deckWidthFor(MissionControl.desks.length, drawer.width, 160)
        bodyHeight: drawer.ui.frame.deckHeight
        closedWidth: drawer.ui.frame.deckClosedWidth

        bottomInset: BarVisibility.focusedFramed ? drawer.ui.frame.thickness : 0

        onDismissed: MissionControl.close()

        glass: true
        liveGlass: Glass.live && !Theme.glass.glassPreferPhoto

        // El monitor enfocado, para la foto del vidrio (la ventana no tiene
        // `screen` puesto: la abre el compositor donde está el foco).
        captureScreen: BarVisibility.focusedScreen

        Loader {
            anchors.fill: parent
            active: drawer.present

            sourceComponent: MissionPanel {
                onDismissed: MissionControl.close()
            }
        }
    }
}
