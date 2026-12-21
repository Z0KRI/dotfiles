// La feature de redimensionar ventanas flotantes desde sus esquinas, como en
// macOS Tahoe: acercas el cursor a una esquina, sale un arco blanco que la
// abraza, y al arrastrarlo la ventana cambia de tamaño. La esquina contraria
// se queda quieta.
//
// Cómo funciona:
//
//   - Una capa transparente por monitor, encima de las ventanas, que solo
//     recibe el ratón en las cuatro esquinas de cada flotante (su máscara).
//     Todo lo demás pasa de largo a tus apps.
//   - Al arrastrar, la máscara se vuelve la pantalla entera (para no perder
//     el ratón si vas rápido) y la shell le dice a Hyprland el tamaño nuevo,
//     una vez por fotograma como mucho. Hyprland lo anima con su curva de
//     ventanas: la ventana sigue al cursor con suavidad, como en el video.
//   - Las tiled no: su tamaño lo decide el layout. Para esas sigue SUPER +
//     clic derecho.
//
// Dónde está cada ventana lo sabe domain/desktop/FloatingWindows.

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core.theme
import qs.domain.desktop

Scope {
    // Para depurar: lo que la shell cree que hay, por monitor, para
    // compararlo con `hyprctl clients -j` en el mismo momento.
    //   qs ipc call resize dump
    IpcHandler {
        target: "resize"

        function dump(): string {
            FloatingWindows.refresh();
            return JSON.stringify(Quickshell.screens.map(screen => ({
                screen: screen.name,
                at: [screen.x, screen.y],
                size: [screen.width, screen.height],
                windows: FloatingWindows.windowsOn(screen)
            })), null, 2);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlay

            required property var modelData

            screen: overlay.modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell-resize"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // ── Las ventanas ──

            readonly property var windows: FloatingWindows.windowsOn(overlay.modelData)

            // Por dirección, para que cada esquina busque la suya: el modelo
            // es solo la lista de direcciones, así las esquinas no se
            // vuelven a crear cada vez que se relee la posición.
            readonly property var byAddress: {
                const map = {};
                for (const w of overlay.windows)
                    map[w.address] = w;
                return map;
            }

            // Cuatro esquinas por ventana: "dirección|esquina".
            readonly property var corners: {
                const out = [];
                for (const w of overlay.windows)
                    for (const c of ["tl", "tr", "bl", "br"])
                        out.push(w.address + "|" + c);
                return out;
            }

            // La caja de una ventana: la que dice Hyprland o, mientras la
            // arrastras, la que va calculando la shell.
            function geometryOf(address) {
                if (overlay.live && overlay.live.address === address)
                    return overlay.live;
                return overlay.byAddress[address] ?? null;
            }

            // ── Arrastrar ──

            property var drag: null      // cómo empezó
            property var live: null      // la caja ahora
            property var sent: null      // la última que se le mandó a Hyprland
            readonly property bool dragging: overlay.drag !== null

            function begin(address, corner, at) {
                const g = overlay.byAddress[address];
                if (!g)
                    return;
                overlay.drag = {
                    address: address,
                    right: corner[1] === "r",
                    bottom: corner[0] === "b",
                    from: at,
                    box: Object.assign({}, g)
                };
                overlay.live = Object.assign({}, g);
                overlay.sent = Object.assign({}, g);
                settle.stop();
                FloatingWindows.dragging = true;
            }

            function move(at) {
                const d = overlay.drag;
                if (!d)
                    return;
                const dx = at.x - d.from.x;
                const dy = at.y - d.from.y;

                const width = Math.max(Theme.resize.minWidth, d.right ? d.box.width + dx : d.box.width - dx);
                const height = Math.max(Theme.resize.minHeight, d.bottom ? d.box.height + dy : d.box.height - dy);

                // La esquina contraria se queda donde estaba.
                overlay.live = {
                    address: d.address,
                    x: d.right ? d.box.x : d.box.x + d.box.width - width,
                    y: d.bottom ? d.box.y : d.box.y + d.box.height - height,
                    width: width,
                    height: height
                };
            }

            function flush() {
                const l = overlay.live;
                const s = overlay.sent;
                if (!l || !s)
                    return;
                if (l.x === s.x && l.y === s.y && l.width === s.width && l.height === s.height)
                    return;
                FloatingWindows.resize(l.address, l.x - s.x, l.y - s.y, l.width, l.height);
                overlay.sent = Object.assign({}, l);
            }

            function end() {
                if (!overlay.drag)
                    return;
                overlay.flush();
                overlay.drag = null;
                FloatingWindows.dragging = false;
                // Dejar que Hyprland termine de animar antes de volver a
                // creerle a él.
                settle.restart();
            }

            // Una vez por fotograma como mucho.
            Timer {
                interval: 16
                repeat: true
                running: overlay.dragging
                onTriggered: overlay.flush()
            }

            Timer {
                id: settle

                interval: 350
                onTriggered: {
                    FloatingWindows.refresh();
                    overlay.live = null;
                    overlay.sent = null;
                }
            }

            // ── Lo que recibe el ratón ──
            //
            // Solo las esquinas; arrastrando, toda la pantalla.
            mask: Region {
                width: overlay.dragging ? overlay.width : 0
                height: overlay.dragging ? overlay.height : 0
                regions: overlay.dragging ? [] : zones.instances
            }

            Instantiator {
                id: zones

                // Las regiones vivas, como lista (Region no acepta un Repeater).
                property var instances: []

                model: overlay.corners

                delegate: Region {
                    required property string modelData

                    readonly property var box: overlay.geometryOf(modelData.split("|")[0])
                    readonly property string corner: modelData.split("|")[1]
                    readonly property bool atRight: corner[1] === "r"
                    readonly property bool atBottom: corner[0] === "b"
                    readonly property int outside: Theme.resize.grabOutside
                    readonly property int inside: Theme.resize.grabInside

                    x: !box ? 0 : (atRight ? box.x + box.width - inside : box.x - outside)
                    y: !box ? 0 : (atBottom ? box.y + box.height - inside : box.y - outside)
                    width: box ? inside + outside : 0
                    height: box ? inside + outside : 0
                }

                onObjectAdded: (index, object) => {
                    const list = zones.instances.slice();
                    list.splice(index, 0, object);
                    zones.instances = list;
                }
                onObjectRemoved: (index, object) => {
                    zones.instances = zones.instances.filter(o => o !== object);
                }
            }

            // ── Lo que se ve ──

            Repeater {
                model: overlay.corners

                delegate: ResizeCorner {
                    id: cornerItem

                    required property string modelData

                    readonly property string address: cornerItem.modelData.split("|")[0]
                    readonly property string which: cornerItem.modelData.split("|")[1]
                    readonly property var box: overlay.geometryOf(cornerItem.address)

                    atRight: cornerItem.which[1] === "r"
                    atBottom: cornerItem.which[0] === "b"
                    visible: cornerItem.box !== null
                    cornerX: cornerItem.box ? cornerItem.box.x + (cornerItem.atRight ? cornerItem.box.width : 0) : 0
                    cornerY: cornerItem.box ? cornerItem.box.y + (cornerItem.atBottom ? cornerItem.box.height : 0) : 0

                    dragging: overlay.drag !== null
                              && overlay.drag.address === cornerItem.address
                              && overlay.drag.right === cornerItem.atRight
                              && overlay.drag.bottom === cornerItem.atBottom

                    // Al acercarte, se relee dónde está: si la ventana se
                    // movió desde la última lectura, la esquina salta a su
                    // sitio en vez de quedarse donde estaba.
                    onEntered: {
                        if (!overlay.dragging)
                            FloatingWindows.refresh();
                    }
                    onDragStarted: at => overlay.begin(cornerItem.address, cornerItem.which, at)
                    onDragMoved: at => overlay.move(at)
                    onDragEnded: overlay.end()
                }
            }
        }
    }
}
