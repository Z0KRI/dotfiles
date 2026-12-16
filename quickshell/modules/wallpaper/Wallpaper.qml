// La feature de los fondos de pantalla:
//   - el fondo de cada monitor (BackgroundWindow), con fundido al cambiar;
//   - el selector, un cajón de tarjetas que sale del borde de abajo (como
//     Mission Control). Se abre desde el menú del sistema: «Fondo de
//     pantalla…».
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

        // Cuántas tarjetas caben a lo ancho, con aire a los lados. Con más
        // fondos que eso, el cajón se desplaza de lado (rueda o flechas).
        // Ancho fijo: no crece con los fondos. Si hay más de los que caben,
        // la fila se desplaza de lado (ver WallpaperPanel).
        bodyWidth: Wallpapers.empty
            ? drawer.ui.px(560)
            : drawer.ui.deckWidthFor(Wallpapers.list.length, drawer.width, 160)
        bodyHeight: drawer.ui.frame.deckHeight
        closedWidth: drawer.ui.frame.deckClosedWidth

        bottomInset: BarVisibility.focusedFramed ? drawer.ui.frame.thickness : 0

        onDismissed: Wallpapers.close()

        Loader {
            anchors.fill: parent
            active: drawer.present

            sourceComponent: WallpaperPanel {
                onDismissed: Wallpapers.close()
            }
        }
    }
}
