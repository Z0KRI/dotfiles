// El panel de notificaciones: lo que va dentro del borde derecho cuando
// engorda (FrameWindow, hueco `notificationPanel`).
//
//   arriba    "Notificaciones" y "Borrar todo"
//   en medio  el historial agrupado por app, como en macOS: una pila por
//             app, la de la notificación más nueva arriba. Tocar una pila la
//             despliega (ver NotificationGroup)
//   abajo     No molestar
//
// Se abre ENCIMA de las ventanas: no les quita espacio.
//
// Mide lo que le da el marco: todo el alto debajo de la pestaña y el ancho
// del panel (Theme.frame.notificationsWidth). El aire de los lados lo pone él.
//
// ── ¿Por qué ScriptModel y no el arreglo directo? ────────────────────────
//
// `Notifications.history` es un arreglo NUEVO cada vez que algo cambia (llega
// una, se descarta otra). Puesto tal cual como modelo, el Repeater borraría y
// volvería a crear todas las tarjetas en cada cambio: si estabas escribiendo
// una respuesta y llega otra notificación, perderías el texto y el foco.
//
// ScriptModel compara la lista nueva con la anterior y solo agrega o quita lo
// que cambió. Por eso el modelo son las CLAVES de los grupos (texto: dos
// claves iguales son la misma pila) y cada pila busca sus entradas en
// `groupOf`, que sí se recalcula. Dentro de la pila pasa lo mismo con los
// ids de cada notificación.

import QtQuick
import Quickshell
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.notifications
import qs.domain.time

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // Se tocó una tarjeta que abrió algo: quien lo usa cierra el panel.
    signal opened()

    readonly property int inset: root.ui.frame.inset

    // ── los grupos ──
    //
    // Uno por app; las del iPhone, aparte de las de la misma app en la
    // computadora ("WhatsApp" y "WhatsApp · iPhone" son dos pilas). El
    // historial ya viene de la más nueva a la más vieja, así que el orden de
    // aparición es el bueno: la pila con lo último que llegó, arriba.
    function groupKey(entry): string {
        return String(entry.appName || "") + (entry.fromPhone ? "\u0001iphone" : "");
    }

    function groupLabel(entry): string {
        const app = String(entry.appName || "");
        return entry.fromPhone && app !== "iPhone" ? app + " · iPhone" : app;
    }

    readonly property var groupOf: {
        const map = {};
        const list = Notifications.history;
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i];
            if (!entry || !entry.source)
                continue;
            const key = root.groupKey(entry);
            if (!map[key])
                map[key] = { key: key, label: root.groupLabel(entry), entries: [] };
            map[key].entries.push(entry);
        }
        return map;
    }

    readonly property var groupKeys: {
        const keys = [];
        const seen = {};
        const list = Notifications.history;
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i];
            if (!entry || !entry.source)
                continue;
            const key = root.groupKey(entry);
            if (!seen[key]) {
                seen[key] = true;
                keys.push(key);
            }
        }
        return keys;
    }

    // Qué pilas están desplegadas, por clave. Se reemplaza el objeto entero
    // para que QML se entere del cambio.
    property var expanded: ({})

    function toggleGroup(key): void {
        const next = Object.assign({}, root.expanded);
        next[key] = !next[key];
        root.expanded = next;
    }

    // "ahora", "hace 5 min", "hace 2 h", "ayer"… Las que se reemitieron al
    // recargar no tienen hora: sin texto.
    function ago(arrived, now): string {
        if (!arrived)
            return "";

        const minutes = Math.floor((now - arrived) / 60000);
        if (minutes < 1)
            return "ahora";
        if (minutes < 60)
            return "hace " + minutes + " min";

        const hours = Math.floor(minutes / 60);
        if (hours < 24)
            return "hace " + hours + " h";
        if (hours < 48)
            return "ayer";
        return "hace " + Math.floor(hours / 24) + " d";
    }

    // ── Arriba ──
    Item {
        id: header

        x: root.inset
        y: root.ui.px(12)
        width: parent.width - root.inset * 2
        height: root.ui.px(34)

        Label {
            anchors.left: parent.left
            anchors.leftMargin: root.ui.px(2)
            anchors.verticalCenter: parent.verticalCenter
            text: "Notificaciones"
            color: Theme.glass.content
            font.pixelSize: root.ui.font.large
            font.weight: Font.Bold
        }

        ChipButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifications.count > 0
            text: "Borrar todo"
            onClicked: Notifications.dismissAll()
        }
    }

    // ── En medio ──
    //
    // Un Flickable con una columna, y no un ListView. Un ListView le pasa el
    // foco a su fila "actual", y al llegar una notificación la actual pasa a
    // ser la nueva de arriba: el campo donde escribías se quedaba sin foco a
    // media palabra. La columna no tiene fila actual, así que no toca el foco.
    Flickable {
        id: list

        x: root.inset
        anchors.top: header.bottom
        anchors.topMargin: root.ui.px(8)
        anchors.bottom: footer.top
        anchors.bottomMargin: root.ui.px(10)
        width: parent.width - root.inset * 2

        clip: true
        contentWidth: width
        contentHeight: cards.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: cards

            width: list.width
            spacing: root.ui.px(8)

            // Entrar con un desvanecido corto.
            //
            // Sin transición de `move`: una pila que se despliega cambia de
            // alto en cada fotograma (ver NotificationGroup), y una transición
            // de la columna empezaría de nuevo en cada uno, a tirones. Las de
            // abajo siguen a la pila directamente, con su misma curva.
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
            }

            Repeater {
                model: ScriptModel {
                    values: root.groupKeys
                }

                delegate: NotificationGroup {
                    id: group

                    required property var modelData

                    readonly property var info: root.groupOf[group.modelData] ?? null

                    width: cards.width
                    entries: group.info ? group.info.entries : []
                    label: group.info ? group.info.label : ""
                    expanded: !!root.expanded[group.modelData]
                    ago: entry => root.ago(entry ? entry.arrived : 0, Clock.now.getTime())

                    onToggleRequested: root.toggleGroup(group.modelData)
                    onOpened: root.opened()
                }
            }
        }
    }

    Column {
        anchors.centerIn: list
        visible: Notifications.count === 0
        spacing: root.ui.px(6)

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            icon: Theme.systemIcons.bell
            size: root.ui.px(22)
            color: Theme.glass.contentMuted
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Sin notificaciones"
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.text(13)
        }
    }

    // ── Abajo: No molestar ──
    Rectangle {
        id: footer

        x: root.inset
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.inset
        width: parent.width - root.inset * 2
        height: root.ui.px(52)
        radius: root.ui.px(20)
        color: Qt.rgba(1, 1, 1, 0.10)

        Rectangle {
            id: moon

            x: root.ui.px(12)
            anchors.verticalCenter: parent.verticalCenter
            width: root.ui.px(28)
            height: root.ui.px(28)
            radius: root.ui.px(14)
            color: DoNotDisturb.active ? Theme.colors.accent : Qt.rgba(1, 1, 1, 0.16)

            Icon {
                anchors.centerIn: parent
                icon: Theme.systemIcons.moon
                size: root.ui.px(14)
                color: Theme.glass.content
            }
        }

        Label {
            anchors.left: moon.right
            anchors.leftMargin: root.ui.px(10)
            anchors.right: toggle.left
            anchors.rightMargin: root.ui.px(10)
            anchors.verticalCenter: parent.verticalCenter
            text: "No molestar"
            color: Theme.glass.content
            font.pixelSize: root.ui.text(13)
            font.weight: Font.DemiBold
        }

        ToggleSwitch {
            id: toggle

            anchors.right: parent.right
            anchors.rightMargin: root.ui.px(12)
            anchors.verticalCenter: parent.verticalCenter
            checked: DoNotDisturb.active
            offColor: Theme.glass.control
            onToggled: DoNotDisturb.toggle()
        }
    }
}
