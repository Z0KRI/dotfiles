// El indicador de Bloq Mayús de macOS Sonoma, cuando la pastilla la tiene
// que dibujar la shell: en las apps que por text-input no dicen dónde está su
// cursor pero por accesibilidad sí (Code). La de las demás apps no se dibuja
// aquí: es la ventana emergente de caps-caret (data/input), que Hyprland
// coloca pegada al cursor. Cuál sale lo decide domain/input/CapsLock.
//
// Una capa transparente por monitor, encima de todo, que NO recibe el ratón
// (máscara vacía): la pastilla nunca te tapa un clic.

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

            Binding {
                target: overlay
                property: "spot"
                value: CapsLock.anchor
                when: CapsLock.shown
                restoreMode: Binding.RestoreNone
            }

            // La pastilla, en coordenadas de esta pantalla.
            readonly property real localX: overlay.spot.x - overlay.modelData.x
            readonly property real localY: overlay.spot.y - overlay.modelData.y

            // Solo en el monitor donde cae.
            readonly property bool here: overlay.localX >= 0 && overlay.localX < overlay.width
                                         && overlay.localY >= 0 && overlay.localY < overlay.height

            readonly property bool showing: CapsLock.shown && overlay.here

            Rectangle {
                id: pill

                // Que no se salga de la pantalla.
                x: Math.min(overlay.localX, overlay.width - pill.width - overlay.ui.px(4))
                y: Math.min(overlay.localY, overlay.height - pill.height - overlay.ui.px(4))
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
