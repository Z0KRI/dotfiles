// La feature de la contraseña: tu shell es el agente de polkit de la sesión
// (ver data/session/PolkitRepository). Cuando algo necesita permisos de
// administrador, sale PolkitDialog al centro del monitor enfocado, encima de
// todo (también de una app en pantalla completa), y se queda con el
// teclado hasta que la escribas o canceles.
//
// La ventana es solo del tamaño de la tarjeta: el resto de la pantalla no
// se oscurece ni se bloquea, como en macOS.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core.theme
import qs.domain.desktop
import qs.domain.session

Scope {
    id: root

    LazyLoader {
        active: Authentication.active

        PanelWindow {
            id: window

            // En el monitor enfocado, con sus medidas.
            screen: Quickshell.screens.find(s => s.name === BarVisibility.focusedScreenName) ?? null

            // Sin anclas: el compositor la centra en el monitor.
            implicitWidth: dialog.width + dialog.margin * 2
            implicitHeight: dialog.height + dialog.margin * 2

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "z0-polkit"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            PolkitDialog {
                id: dialog

                ui: Theme.metricsFor(BarVisibility.focusedScreenName)
                x: dialog.margin
                y: dialog.margin
            }
        }
    }
}
