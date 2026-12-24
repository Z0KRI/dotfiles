// La feature de capturas desde el teclado. Abre la puerta del IPC para que los
// atajos de Hyprland hagan lo mismo que los botones del Centro de control (las
// reglas viven en QuickActions).
//
//   qs ipc call capture region   eliges una zona       (SUPER + SHIFT + S)
//   qs ipc call capture screen   el monitor enfocado   (SUPER + SHIFT + 3)
//   qs ipc call capture color    selector de color
//
// Y pone el velo que esconde el cursor mientras se toma la foto: transparente,
// encima de todo, un instante. El cursor lo elige la ventana que tiene debajo,
// y esta pide que no haya ninguno. (cursor:invisible de Hyprland no sirve: con
// la pantalla quieta, a veces no se redibuja y el cursor sale igual.)

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.domain.desktop

Scope {
    id: root

    IpcHandler {
        target: "capture"

        function region(): void {
            QuickActions.screenshot();
        }

        function screen(): void {
            QuickActions.screenshotScreen();
        }

        function color(): void {
            QuickActions.pickColor();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: veil

            required property var modelData

            screen: veil.modelData
            visible: QuickActions.shooting

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "z0-capture"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
            }
        }
    }
}
