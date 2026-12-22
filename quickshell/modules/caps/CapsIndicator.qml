// El indicador de Bloq Mayús de macOS Sonoma: la pastilla azul con ⇪ debajo
// del cursor de texto.
//
// Este módulo no dibuja nada. La pastilla es la ventana emergente de
// caps-caret (data/input), que Hyprland coloca pegada al cursor de texto:
// ninguna ventana de la shell puede ponerse ahí, porque la shell no sabe
// dónde está el cursor. Lo que hace este módulo es ponerlo en marcha: los
// singletons de QML no existen hasta que alguien los usa, y sin esto
// domain/input/CapsLock nunca le diría a caps-caret cómo se ve la pastilla.
//
// Si la app no dice dónde está su cursor (Code, Warp), no sale nada: la
// pastilla va debajo del cursor de texto o en ningún lado.

import QtQuick
import Quickshell
import qs.domain.input

Scope {
    readonly property bool engaged: CapsLock.engaged
}
