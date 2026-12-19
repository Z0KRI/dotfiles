pragma Singleton

// CASO DE USO: si la chuleta está abierta. Una sola fuente de verdad para el
// atajo (IPC), el panel y cualquier botón que la abra más adelante.
//
// Sale del borde de abajo, el mismo que comparten Spotlight, el portapapeles,
// Mission Control y los fondos: uno a la vez, y quién lo tiene lo decide
// BottomEdge. Aquí `shown` solo pregunta si es de la chuleta.
//
// Al cerrarse se borra lo que escribiste. Una chuleta que se abre con el
// filtro de la vez pasada enseña cuatro atajos y parece rota.

import Quickshell
import qs.domain.desktop

Singleton {
    id: root

    readonly property bool shown: BottomEdge.owner === "shortcuts"

    function open(): void {
        Keybinds.clear();
        BottomEdge.claim("shortcuts");
    }

    function close(): void {
        BottomEdge.release("shortcuts");
    }

    function toggle(): void {
        if (root.shown)
            root.close();
        else
            root.open();
    }
}
