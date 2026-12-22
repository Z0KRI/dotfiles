// TEMPLATE: ventana de capa transparente para la isla, pegada al borde
// superior y centrada. No empuja ventanas, vive en la capa overlay (encima de
// la pantalla completa) y solo recibe el ratón dentro de `maskItem`.
//
// Mide lo que le diga quien la usa (implicitWidth/Height), no la pantalla
// entera: cada ventana mapeada tiene sus búferes del tamaño de la ventana, y
// uno de 1920×1080 transparente son ~8 MB por búfer para dibujar un notch.

import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    // El item cuya forma recibe el ratón. null = la ventana no existe para el
    // escritorio y los clics la atraviesan.
    property Item maskItem: null

    default property alias content: contentHolder.data

    // Solo arriba: layer-shell la centra en horizontal.
    anchors.top: true

    color: "transparent"

    // No empuja ventanas. Es una isla flotante, no una barra.
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "z0-island"

    // `overlay` es la capa que se dibuja por encima de las ventanas en pantalla
    // completa. Por eso una notificación aparece encima de un vídeo o un juego
    // sin reglas especiales. (Si aun así no se ve: Hyprland puede estar usando
    // direct scanout, que se salta el compositor entero —
    // `hyprctl getoption render:direct_scanout`.)
    WlrLayershell.layer: WlrLayer.Overlay

    // Teclado bajo demanda, y solo mientras el puntero está encima o ya
    // estás escribiendo en ella.
    //
    // Las superficies de layer-shell no reciben teclas salvo que lo pidan, así
    // que sin esto un campo de texto dentro de la island no escribe nada: ves
    // el cursor parpadear y no entra ni una letra.
    //
    // `OnDemand` y no `Exclusive`: el compositor solo le da el teclado si haces
    // clic dentro. Pero Hyprland, al APARECER una capa `OnDemand`, le da el
    // teclado sin clic: cada notificación le quitaba el foco a tu ventana un
    // momento (se perdían letras, y la app soltaba el campo de texto, con lo
    // que el indicador de Bloq Mayús se iba). Por eso aparece con `None` y
    // pide el teclado solo cuando el puntero entra; lo mantiene mientras lo
    // tenga (`Window.active`), para que escribir una respuesta no se corte si
    // el puntero sale.
    WlrLayershell.keyboardFocus: root.maskItem !== null && (hover.hovered || contentHolder.Window.active)
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    mask: Region {
        item: root.maskItem
    }

    Item {
        id: contentHolder
        anchors.fill: parent

        // Solo llega dentro de la máscara: fuera, el ratón atraviesa.
        HoverHandler {
            id: hover
        }
    }
}