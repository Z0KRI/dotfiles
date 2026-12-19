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

    // El liquid glass de cada pieza (ver FloatingSurface): en vivo con
    // hyprglass, o la foto que toma el marco al abrir.
    property bool liveGlass: false
    property var glassSource: null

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
            //
            // Una pastilla chica y no una tarjeta vacía a todo lo ancho.
            Item {
                width: stack.width
                height: root.ui.px(28)
                visible: Notifications.count === 0

                FloatingSurface {
                    liveGlass: root.liveGlass
                    glassSource: root.glassSource
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: empty.implicitWidth + root.ui.px(24)
                    height: parent.height
                    radius: height / 2

                    Label {
                        id: empty

                        anchors.centerIn: parent
                        text: "Sin notificaciones"
                        color: Theme.glass.contentMuted
                        font.pixelSize: root.ui.text(12)
                    }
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
                        liveGlass: root.liveGlass
                        glassSource: root.glassSource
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
            //
            // Como el del Centro de control: el círculo se pone blanco con el
            // ícono en tu acento, y se toca toda la tarjeta.
            FloatingSurface {
                liveGlass: root.liveGlass
                glassSource: root.glassSource
                width: stack.width
                height: root.ui.px(60)
                radius: root.ui.glass.tileRadius
                lit: dndHover.hovered
                scale: dndTap.pressed ? 0.97 : 1

                Behavior on scale {
                    NumberAnimation { duration: 120 }
                }

                HoverHandler {
                    id: dndHover
                }

                TapHandler {
                    id: dndTap
                    onTapped: DoNotDisturb.toggle()
                }

                Rectangle {
                    id: moon

                    x: root.ui.px(12)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.ui.px(36)
                    height: root.ui.px(36)
                    radius: width / 2
                    color: DoNotDisturb.active ? Theme.glass.controlOn : Theme.glass.control

                    Behavior on color {
                        ColorAnimation { duration: Theme.motion.duration }
                    }

                    Icon {
                        anchors.centerIn: parent
                        icon: Theme.systemIcons.moon
                        size: Math.round(parent.width * 0.5)
                        color: DoNotDisturb.active ? Theme.colors.accent : Theme.glass.content
                    }
                }

                Column {
                    anchors.left: moon.right
                    anchors.leftMargin: root.ui.px(10)
                    anchors.right: parent.right
                    anchors.rightMargin: root.ui.px(12)
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: "No molestar"
                        color: Theme.glass.content
                        font.pixelSize: root.ui.font.normal
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: DoNotDisturb.active ? "Activado" : "Desactivado"
                        color: Theme.glass.contentMuted
                        font.pixelSize: root.ui.text(12)
                    }
                }
            }

            // ── Widget: el calendario ──
            //
            // Lo que antes salía al tocar el reloj: el reloj ahora abre todo
            // esto, así que el calendario vive aquí, como en macOS. Arriba el
            // día de la semana en tu acento y la fecha; el botón redondo abre
            // la app de calendario. Abre siempre en el mes actual.
            FloatingSurface {
                liveGlass: root.liveGlass
                glassSource: root.glassSource
                width: stack.width
                height: calendarBody.implicitHeight + root.ui.px(28)
                radius: root.ui.glass.tileRadius

                Column {
                    id: calendarBody

                    x: root.ui.px(16)
                    y: root.ui.px(14)
                    width: parent.width - root.ui.px(32)
                    spacing: root.ui.px(10)

                    Item {
                        width: parent.width
                        height: dateLines.implicitHeight

                        Column {
                            id: dateLines

                            anchors.left: parent.left
                            anchors.right: openCalendar.visible ? openCalendar.left : parent.right
                            anchors.rightMargin: root.ui.px(8)

                            Label {
                                width: parent.width
                                text: Clock.now.toLocaleDateString(Clock.locale, "dddd").toUpperCase()
                                color: Theme.colors.accent
                                font.pixelSize: root.ui.text(11)
                                font.weight: Font.Bold
                                font.letterSpacing: root.ui.px(1)
                            }

                            Label {
                                width: parent.width
                                text: Clock.now.toLocaleDateString(Clock.locale, "d 'de' MMMM")
                                color: Theme.glass.content
                                font.pixelSize: root.ui.font.large
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }
                        }

                        GlassCircleButton {
                            id: openCalendar

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.ui.px(30)
                            height: root.ui.px(30)
                            visible: Clock.hasCalendarApp
                            icon: Theme.systemIcons.calendar
                            iconSize: root.ui.px(14)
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
                        firstDayOfWeek: Clock.firstDayOfWeek
                        today: Clock.now
                        contentColor: Theme.glass.content

                        Component.onCompleted: calendar.showToday()
                    }
                }
            }
        }
    }
}
