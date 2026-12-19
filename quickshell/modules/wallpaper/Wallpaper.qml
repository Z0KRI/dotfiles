// La feature de los fondos de pantalla:
//   - el fondo de cada monitor (BackgroundWindow), con fundido al cambiar;
//   - el selector, un cajón de tarjetas que sale del borde de abajo (como
//     Mission Control), con el mismo liquid glass. Se abre desde el menú del
//     sistema: «Fondo de pantalla…».
//
// Los fondos son las imágenes de ~/Pictures/Wallpapers: se agregan y se
// quitan solos (data/wallpaper/WallpaperRepository).
//
// Por IPC:
//   qs ipc call wallpaper toggle|open|close   el selector
//   qs ipc call wallpaper next|previous       el siguiente / anterior

import QtQuick
import Quickshell
import Quickshell.Io

import qs.core.theme
import qs.core.components.templates
import qs.domain.desktop

Scope {
    id: root

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            Wallpapers.toggle();
        }
        function open(): void {
            Wallpapers.open();
        }
        function close(): void {
            Wallpapers.close();
        }
        function next(): void {
            Wallpapers.step(1);
        }
        function previous(): void {
            Wallpapers.step(-1);
        }
    }

    // El fondo, uno por monitor. El mismo en todos.
    Variants {
        model: Quickshell.screens

        BackgroundWindow {
            required property var modelData

            screen: modelData
            source: Wallpapers.source
        }
    }

    // El selector.
    DrawerWindow {
        id: drawer

        // Sale en el monitor enfocado: sus medidas son las de ese monitor.
        ui: Theme.metricsFor(BarVisibility.focusedScreenName)

        namespace: "z0-wallpapers"
        attach: "bottom"
        open: Wallpapers.shown

        // A la medida de los fondos que haya, hasta un máximo (deckCards).
        // Con más, deja de crecer y la fila se desplaza de lado (ver
        // WallpaperPanel).
        bodyWidth: Wallpapers.empty
            ? drawer.ui.px(560)
            : drawer.ui.deckWidthFor(Wallpapers.list.length, drawer.width, 160)
        bodyHeight: drawer.ui.frame.deckHeight
        closedWidth: drawer.ui.frame.deckClosedWidth

        bottomInset: BarVisibility.focusedFramed ? drawer.ui.frame.thickness : 0

        onDismissed: Wallpapers.close()

        glass: true
        liveGlass: Glass.live && !Theme.glass.glassPreferPhoto

        // El monitor enfocado, para la foto del vidrio (la ventana no tiene
        // `screen` puesto: la abre el compositor donde está el foco).
        captureScreen: BarVisibility.focusedScreen

        Loader {
            anchors.fill: parent
            active: drawer.present

            sourceComponent: WallpaperPanel {
                onDismissed: Wallpapers.close()
            }
        }
    }
}
