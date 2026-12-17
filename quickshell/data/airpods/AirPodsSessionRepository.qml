// REPOSITORIO: lo que la shell recuerda de tus AirPods durante la sesión.
//
// Hoy es una sola cosa: a qué salida de los AirPods ya se le pasó el sonido
// ("<dirección>#<id del nodo de PipeWire>"). Sirve para que reiniciar la
// shell (pkill qs; qs -d, o después de ./update.sh) no se confunda con "se
// acaban de conectar" y te vuelva a quitar la salida que elegiste.
//
// Vive en $XDG_RUNTIME_DIR, un tmpfs que se borra al cerrar sesión: sobrevive
// a reiniciar la shell, no a reiniciar la PC. Es justo lo que queremos: en
// una sesión nueva, los AirPods conectados son una conexión nueva.
//
// Datos planos hacia afuera: un texto y si ya se leyó el archivo.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/z0-airpods.json"

    // ¿ya se leyó? Antes de eso no se sabe si esta conexión ya se atendió.
    property bool ready: false

    // "<dirección>#<id del nodo>", o "" si ninguna.
    readonly property string routed: store.routed

    function setRouted(key: string): void {
        if (store.routed !== key)
            store.routed = key;
    }

    FileView {
        path: root.path

        onAdapterUpdated: writeAdapter()

        onLoaded: root.ready = true

        // La primera vez de la sesión el archivo no existe: se crea vacío.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
            root.ready = true;
        }

        adapter: JsonAdapter {
            id: store

            property string routed: ""
        }
    }
}
