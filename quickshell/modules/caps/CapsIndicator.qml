// El indicador de Bloq Mayús de macOS Sonoma, cuando la pastilla la tiene
// que dibujar la shell: en las apps que por text-input no dicen dónde está su
// cursor pero por accesibilidad sí (Code). La de las demás apps no se dibuja
// aquí: es la ventana emergente de caps-caret (data/input), que Hyprland
// coloca pegada al cursor. Cuál sale lo decide domain/input/CapsLock.
//
// Una capa transparente por monitor, encima de todo, que NO recibe el ratón
// (máscara vacía): la pastilla nunca te tapa un clic.
//
// La capa solo existe mientras la pastilla se ve (y lo que tarda en
// encogerse). Es a pantalla completa, y una ventana así cuesta unos 60 MB de
// memoria gráfica aunque no pinte nada; escondida, Qt lo suelta todo. Por eso
// las medidas salen de la pantalla (modelData) y no de la ventana: escondida,
// la ventana no mide nada.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core.theme
import qs.core.components.atoms
import qs.domain.input

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlay

            required property var modelData

            readonly property Metrics ui: Theme.metricsFor(overlay.modelData.name)

            screen: overlay.modelData
            visible: overlay.showing || pill.opacity > 0

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-caps"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Nada recibe el ratón.
            mask: Region {}

            // Dónde va. Se queda en el último sitio al irse, para que se
            // encoja ahí y no salte a una esquina.
            property point spot: Qt.point(0, 0)

            // Se copia solo mientras se muestra. Con un Binding, al apagarse
            // llegaba primero el ancla vacía (0, 0): la pastilla se encogía en
            // la esquina, y al volver a salir en otro monitor, el de (0, 0)
            // creaba su ventana para nada.
            function follow(): void {
                if (CapsLock.shown)
                    overlay.spot = CapsLock.anchor;
            }

            Connections {
                target: CapsLock

                function onAnchorChanged() {
                    overlay.follow();
                }
            }

            Component.onCompleted: overlay.follow()

            // La pastilla, en coordenadas de esta pantalla.
            readonly property real localX: overlay.spot.x - overlay.modelData.x
            readonly property real localY: overlay.spot.y - overlay.modelData.y

            // Solo en el monitor donde cae.
            readonly property bool here: overlay.localX >= 0 && overlay.localX < overlay.modelData.width
                                         && overlay.localY >= 0 && overlay.localY < overlay.modelData.height

            readonly property bool showing: CapsLock.shown && overlay.here

            Rectangle {
                id: pill

                // Que no se salga de la pantalla.
                x: Math.min(overlay.localX, overlay.modelData.width - pill.width - overlay.ui.px(4))
                y: Math.min(overlay.localY, overlay.modelData.height - pill.height - overlay.ui.px(4))
                width: overlay.ui.px(Theme.capsLock.width)
                height: overlay.ui.px(Theme.capsLock.height)
                radius: height / 2
                color: Theme.colors.accent

                // Crece desde su esquina de arriba a la izquierda, la que
                // está pegada al cursor, con un rebote corto (igual que la de
                // caps-caret).
                transformOrigin: Item.TopLeft
                scale: overlay.showing ? 1 : 0.4
                opacity: overlay.showing ? 1 : 0

                Behavior on scale {
                    NumberAnimation {
                        duration: overlay.showing ? Theme.capsLock.openDuration : Theme.capsLock.closeDuration
                        easing.type: overlay.showing ? Easing.OutBack : Easing.InCubic
                        easing.overshoot: Theme.capsLock.openOvershoot
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: overlay.showing ? Theme.capsLock.openDuration / 2 : Theme.capsLock.closeDuration
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    icon: Theme.capsLock.icon
                    size: overlay.ui.px(Theme.capsLock.iconSize)
                    color: "white"
                }
            }
        }
    }
}
