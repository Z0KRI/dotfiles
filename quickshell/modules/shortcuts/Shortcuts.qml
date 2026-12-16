// La feature de la chuleta: todos tus atajos de Hyprland en una lista que se
// busca, en un cajón que sale del borde de abajo del marco, en el monitor
// enfocado. Su contenido existe solo mientras se ve.
//
// Por IPC, para el atajo de Hyprland:
//   qs ipc call shortcuts open|close|toggle

import QtQuick
import Quickshell
import Quickshell.Io

import qs.core.theme
import qs.core.components.templates
import qs.domain.desktop
import qs.domain.shortcuts

Scope {
    id: root

    IpcHandler {
        target: "shortcuts"

        function toggle(): void {
            ShortcutsControl.toggle();
        }
        function open(): void {
            ShortcutsControl.open();
        }
        function close(): void {
            ShortcutsControl.close();
        }
    }

    DrawerWindow {
        id: drawer

        // Sale en el monitor enfocado: sus medidas son las de ese monitor.
        ui: Theme.metricsFor(BarVisibility.focusedScreenName)

        namespace: "z0-shortcuts"
        attach: "bottom"
        open: ShortcutsControl.shown

        bodyWidth: drawer.ui.frame.shortcutsWidth
        closedWidth: drawer.ui.frame.spotlightClosedWidth

        // Lo que mide su contenido; mientras no existe, lo mínimo, para que
        // crezca hacia algo con sentido.
        bodyHeight: panel.item ? panel.item.implicitHeight : drawer.ui.px(160)

        bottomInset: BarVisibility.focusedFramed ? drawer.ui.frame.thickness : 0

        onDismissed: ShortcutsControl.close()

        Loader {
            id: panel

            anchors.fill: parent
            active: drawer.present

            sourceComponent: ShortcutsPanel {
                onDismissed: ShortcutsControl.close()
            }
        }
    }
}
