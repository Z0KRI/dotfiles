// REPOSITORIO: LibrePods, el programa que habla el protocolo de los AirPods
// (modos de ruido, detección de conversación, batería de cada pieza).
//
// LibrePods no tiene una API para otros programas. Lo que sí tiene es su
// ícono de bandeja (StatusNotifierItem), y ese ícono publica por D-Bus:
//   - un menú (DBusMenu) con los modos de ruido como opciones marcables y la
//     detección de conversación como casilla;
//   - un tooltip con la batería: "L: 80% R: 75% C: 40%" en la versión nueva
//     (Rust) o "Left: 80%, Right: 75%, Case: 40%" en la vieja (Qt).
// Quickshell lee las dos cosas (Quickshell.Services.SystemTray), así que tu
// shell usa ese menú como API: lee qué opción está marcada y la "pulsa".
// No hay que parchear LibrePods y sirve con las dos versiones.
//
// Para que haya bandeja alguien tiene que hospedarla: al usar SystemTray tu
// shell se registra como StatusNotifierWatcher. LibrePods (Rust) se cierra
// si al arrancar no encuentra uno, por eso lo arranca la shell DESPUÉS de
// registrarse, y no el autostart de Hyprland.
//
// Datos planos hacia afuera: nunca objetos de la bandeja ni del menú.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

Singleton {
    id: root

    // Cómo se arranca. --start-minimized es de la versión nueva (la del AUR
    // librepods-rust-git); la vieja (Qt) usa --hide.
    readonly property var command: ["librepods", "--start-minimized"]

    // Su ícono en la bandeja. La versión nueva se identifica como
    // "librepods" y se titula "AirPods"; la vieja usa el nombre del programa.
    readonly property var item: SystemTray.items.values.find(
        entry => /librepods/i.test(entry.id) || entry.title === "AirPods") ?? null

    readonly property bool running: root.item !== null

    // ¿está instalado? Se mira al arrancar la shell (ver abajo); y si corre,
    // lo está aunque se haya instalado después.
    property bool found: false
    readonly property bool installed: root.found || root.running

    // Modo Apple: ¿/etc/bluetooth/main.conf tiene el DeviceID de Apple? Lo
    // pone ./install.sh --airpods. No se mira al arrancar: solo cuando alguien
    // lo pregunta (Ajustes › AirPods), con un grep que dura milisegundos.
    readonly property string bluetoothConf: "/etc/bluetooth/main.conf"
    property bool appleMode: false

    function refreshAppleMode(): void {
        if (!appleProbe.running)
            appleProbe.running = true;
    }

    // El tooltip tal cual: título y descripción juntos (cada versión pone la
    // batería en uno distinto).
    readonly property string batteryText: root.item
        ? (root.item.tooltipTitle + " " + root.item.tooltipDescription)
        : ""

    // ── lo que Quickshell olvida ──────────────────────────────────
    //
    // Al cambiar de modo, LibrePods avisa solo lo que cambió (qué opción
    // quedó marcada: "toggle-state"), como manda el estándar DBusMenu. Pero
    // Quickshell (0.3.2, y master igual) aplica ese aviso parcial
    // reiniciando todo lo que no vino en él (DBusMenuItem::updateProperties
    // en src/dbus/dbusmenu/dbusmenu.cpp: `removed.isEmpty() || ...`). En la
    // práctica las opciones dejan de ser marcables ("toggle-type" vuelve a
    // None), a veces todas a la vez; el texto sobrevive porque QML lee la
    // etiqueta limpia, que ese camino no borra. AirPods.qml solo reconoce
    // como modo una opción marcable, así que los botones desaparecen, y no
    // regresan: LibrePods no vuelve a mandar el menú entero.
    //
    // Arreglo: se recuerda por posición el último texto y tipo vistos de cada
    // opción; "marcable" se gana y no se pierde. Lo marcado ("toggle-state")
    // sí llega bien en el aviso, así que eso no se toca. Cuando Quickshell lo
    // corrija, esto deja de hacer falta (y no estorba mientras tanto).
    //
    // Límite: la memoria tiene que ver el menú sano una vez. Al arrancar la
    // shell Quickshell lo pide entero, así que lo ve; pero si se recarga la
    // configuración con el menú ya dañado (los objetos del menú sobreviven a
    // la recarga, la memoria no), los botones faltan hasta reiniciar
    // LibrePods o la shell.
    //
    // Es un objeto plano y se modifica sin reasignarlo, a propósito: así
    // `entries` no se recalcula por escribir en él. Se vacía cuando el ícono
    // de LibrePods cambia (lo reiniciaste): sus opciones pueden ser otras.
    property var known: ({})
    onItemChanged: root.known = ({})

    // Una opción del menú tal como es, rellenando lo que Quickshell borró.
    function describe(entry, index) {
        const seen = root.known[index];

        // Los separadores no tienen texto ni tipo: no hay nada que recordar.
        if (entry.isSeparator)
            return { text: "", separator: true, checkable: false };

        // El texto: el de ahora, o el recordado si Quickshell lo dejó en
        // blanco (en 0.3.2 el texto sobrevive, pero no cuesta cubrirlo).
        const text = entry.text !== "" ? entry.text : (seen?.text ?? "");

        // Marcable: solo se gana, nunca se pierde. Quickshell lo regresa a
        // "no marcable" en cada aviso parcial (y a veces en todas las
        // opciones a la vez), así que un "no" de su parte no vale si esta
        // misma opción, con este mismo texto, ya fue marcable antes.
        const sameEntry = seen !== undefined && seen.text === text;
        const checkable = entry.buttonType !== QsMenuButtonType.None
                          || (sameEntry && seen.checkable);

        const info = { text: text, separator: false, checkable: checkable };
        root.known[index] = info;
        return info;
    }

    // Las opciones del menú, en plano. `checked` es lo que LibrePods tiene
    // marcado ahora: el modo de ruido actual, si la detección está encendida.
    readonly property var entries: {
        const list = opener.children ? opener.children.values : [];
        const out = [];

        for (let i = 0; i < list.length; ++i) {
            const entry = list[i];
            if (!entry)
                continue;

            const info = root.describe(entry, i);
            if (info.separator)
                continue;

            out.push({
                text: info.text,
                enabled: entry.enabled,
                checkable: info.checkable,
                checked: entry.checkState === Qt.Checked
            });
        }

        return out;
    }

    // "Pulsar" una opción, por su texto: lo mismo que hacer clic en ella en el
    // menú de la bandeja. Por el texto recordado, no el de Quickshell: el de
    // una opción ya pulsada puede estar en blanco (ver arriba).
    function trigger(text): void {
        const list = opener.children ? opener.children.values : [];

        for (let i = 0; i < list.length; ++i) {
            if (list[i] && root.describe(list[i], i).text === text) {
                list[i].triggered();
                return;
            }
        }
    }

    function start(): void {
        Quickshell.execDetached(root.command);
    }

    // Mantiene el menú cargado mientras exista el ícono: sin un "opener",
    // Quickshell no pide el menú a LibrePods.
    QsMenuOpener {
        id: opener
        menu: root.item ? root.item.menu : null
    }

    Process {
        id: appleProbe
        command: ["grep", "-qiE",
            "^[[:space:]]*DeviceID[[:space:]]*=[[:space:]]*bluetooth:004c:", root.bluetoothConf]
        onExited: (exitCode, exitStatus) => root.appleMode = exitCode === 0
    }

    // Al arrancar la shell: si LibrePods está instalado y no corre, se
    // arranca. Para entonces la bandeja ya está registrada (la lectura de
    // `item` de arriba la creó). Si no está instalado no se intenta nada y
    // todo lo de los AirPods se queda en "audífonos normales".
    //   salida 2: no está instalado · 1: instalado, no corre · 0: ya corre
    Process {
        command: ["sh", "-c",
            "command -v librepods >/dev/null || exit 2; pgrep -x librepods >/dev/null || exit 1"]
        running: true
        onExited: (exitCode, exitStatus) => {
            root.found = exitCode !== 2;
            if (exitCode === 1)
                root.start();
        }
    }
}
