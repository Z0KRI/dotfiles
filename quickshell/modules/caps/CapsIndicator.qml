// El indicador de Bloq Mayús de macOS Sonoma: una pastilla azul con ⇪ que
// aparece debajo del cursor de texto mientras Bloq Mayús está activado (o un
// momento junto al puntero, si la app no dice dónde está su cursor). Dónde y
// cuándo lo decide domain/input/CapsLock.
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

            // La pastilla, en coordenadas de esta pantalla.
            readonly property real localX: CapsLock.anchor.x - overlay.modelData.x
            readonly property real localY: CapsLock.anchor.y - overlay.modelData.y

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
                // está pegada al cursor, con un rebote corto.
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

                // Al escribir, sigue al cursor con suavidad. Escondida, salta
                // directo: así aparece donde va y no viene volando.
                Behavior on x {
                    enabled: pill.opacity > 0.5
                    NumberAnimation { duration: Theme.capsLock.followDuration; easing.type: Easing.OutCubic }
                }
                Behavior on y {
                    enabled: pill.opacity > 0.5
                    NumberAnimation { duration: Theme.capsLock.followDuration; easing.type: Easing.OutCubic }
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
