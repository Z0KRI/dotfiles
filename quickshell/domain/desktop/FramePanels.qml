pragma Singleton

// DOMINIO: qué cajón de la DERECHA del marco está abierto en cada monitor
// (el Centro de control o la batería; "" si ninguno).
//
// Los cajones son estado de cada BarFrame, y nadie más los veía. Lo necesita
// lo que comparte ese borde sin ser parte del marco (la tira de uso de IA):
// para guardarse mientras hay algo abierto y no quedar encima.

import QtQuick
import Quickshell

Singleton {
    id: root

    // nombre del monitor → nombre del cajón. Se reasigna entero: así lo que
    // lo lee se recalcula.
    property var rightDrawers: ({})

    function setRightDrawer(screenName, drawer): void {
        if ((root.rightDrawers[screenName] ?? "") === drawer)
            return;
        const next = Object.assign({}, root.rightDrawers);
        next[screenName] = drawer;
        root.rightDrawers = next;
    }

    function rightDrawerOn(screenName): string {
        return root.rightDrawers[screenName] ?? "";
    }
}
