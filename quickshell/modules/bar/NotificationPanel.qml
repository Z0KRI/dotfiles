// El centro de notificaciones, como en macOS: se abre desde el reloj y
// FLOTA encima de las ventanas, sin negro detrás y sin quitarles espacio
// (FrameWindow, hueco `notificationPanel`).
//
// Una sola columna que se desplaza, de arriba abajo:
//
//   "Borrar todo"   solo si hay algo
//   las pilas       el historial agrupado por app: una pila por app, la de
//                   la notificación más nueva arriba. Tocar una pila la
//                   despliega (ver NotificationGroup)
//   los widgets     No molestar y el calendario (el que antes abría el
//                   reloj), debajo de todo, como los widgets de macOS
//
// Cada pieza trae su propio fondo oscuro (Theme.glass.floating): debajo
// puede haber cualquier ventana. Lo que no tiene pieza es transparente y no
// recibe el ratón: `usedHeight` le dice al marco hasta dónde llega.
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
import qs.core.components.organisms
import qs.domain.notifications
import qs.domain.time

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // Se tocó una tarjeta que abrió algo: quien lo usa cierra el panel.
    signal opened()

    // Hasta dónde llega lo que se ve, desde arriba. Lo de debajo, al ratón
    // no le toca (FrameWindow.notificationsHeight).
    readonly property real usedHeight: list.y + list.height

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

    // ── La columna ──
    //
    // Un Flickable con una columna, y no un ListView. Un ListView le pasa el
    // foco a su fila "actual", y al llegar una notificación la actual pasa a
    // ser la nueva de arriba: el campo donde escribías se quedaba sin foco a
    // media palabra. La columna no tiene fila actual, así que no toca el foco.
    //
    // Mide lo que su contenido, hasta el alto de la pantalla: con pocas
    // notificaciones no deja una franja invisible que se coma los clics.
    Flickable {
        id: list

        x: root.inset
        y: root.ui.px(8)
        width: parent.width - root.inset * 2
        height: Math.max(0, Math.min(stack.height, parent.height - list.y - root.inset))

        clip: true
        contentWidth: width
        contentHeight: stack.height
        interactive: stack.height > list.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: stack

            width: list.width
            spacing: root.ui.px(8)

            // ── "Borrar todo" ──
            Item {
                width: stack.width
                height: root.ui.px(28)
                visible: Notifications.count > 0

                ChipButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Borrar todo"
                    fill: Theme.glass.floating
                    fillHover: Theme.glass.floatingHover
                    onClicked: Notifications.dismissAll()
                }
            }

            // ── Sin nada ──
            Rectangle {
                width: stack.width
                height: root.ui.px(52)
                visible: Notifications.count === 0
                radius: root.ui.px(20)
                color: Theme.glass.floating
                border.width: 1
                border.color: Theme.glass.floatingEdge

                Label {
                    anchors.centerIn: parent
                    text: "Sin notificaciones"
                    color: Theme.glass.contentMuted
                    font.pixelSize: root.ui.text(13)
                }
            }

            // ── Las pilas ──
            Column {
                id: cards

                width: stack.width
                spacing: root.ui.px(8)
                visible: Notifications.count > 0

                // Entrar con un desvanecido corto.
                //
                // Sin transición de `move`: una pila que se despliega cambia
                // de alto en cada fotograma (ver NotificationGroup), y una
                // transición de la columna empezaría de nuevo en cada uno, a
                // tirones. Las de abajo siguen a la pila directamente, con su
                // misma curva.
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

            // Un poco más de aire entre las notificaciones y los widgets.
            Item {
                width: 1
                height: root.ui.px(4)
            }

            // ── Widget: No molestar ──
            Rectangle {
                width: stack.width
                height: root.ui.px(52)
                radius: root.ui.px(20)
                color: Theme.glass.floating
                border.width: 1
                border.color: Theme.glass.floatingEdge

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

            // ── Widget: el calendario ──
            //
            // Lo que antes salía al tocar el reloj: el reloj ahora abre todo
            // esto, así que el calendario vive aquí, como en macOS. Se crea al
            // abrir el centro, y abre siempre en el mes actual.
            Rectangle {
                width: stack.width
                height: calendarBody.implicitHeight + root.ui.px(24)
                radius: root.ui.px(20)
                color: Theme.glass.floating
                border.width: 1
                border.color: Theme.glass.floatingEdge

                Column {
                    id: calendarBody

                    x: root.ui.px(14)
                    y: root.ui.px(12)
                    width: parent.width - root.ui.px(28)
                    spacing: root.ui.px(8)

                    Item {
                        width: parent.width
                        height: Math.max(date.implicitHeight, openCalendar.height)

                        Label {
                            id: date

                            anchors.left: parent.left
                            anchors.right: openCalendar.visible ? openCalendar.left : parent.right
                            anchors.rightMargin: root.ui.px(8)
                            anchors.verticalCenter: parent.verticalCenter
                            text: Clock.longDate
                            color: Theme.glass.content
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        ChipButton {
                            id: openCalendar

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Clock.hasCalendarApp
                            icon: Theme.systemIcons.calendar
                            text: "Abrir"
                            onClicked: {
                                Clock.openCalendarApp();
                                root.opened();
                            }
                        }
                    }

                    CalendarView {
                        id: calendar

                        anchors.horizontalCenter: parent.horizontalCenter
                        locale: Clock.locale
                        today: Clock.now
                        contentColor: Theme.glass.content

                        Component.onCompleted: calendar.showToday()
                    }
                }
            }
        }
    }
}
