// Las notificaciones de UNA app en el panel, como en macOS: una pila.
//
//   cerrada   la más nueva encima y, debajo, una o dos láminas asomando:
//             "hay más". La tarjeta dice cuántas ("3 notificaciones más").
//             Tocarla despliega la pila.
//   abierta   arriba el nombre de la app, "Mostrar menos" y una × que
//             descarta todas las de esa app; debajo, cada notificación en su
//             tarjeta, con su propia × al pasar el ratón.
//
// Con una sola notificación no hay pila: la tarjeta va sola y tocarla la
// abre, como antes.
//
// ── el movimiento ─────────────────────────────────────────────────
//
// Abrir y cerrar es UN solo número, `progress` (0 cerrada, 1 abierta), igual
// que la isla y los cajones. Con él se mueven a la vez:
//   - el alto del grupo (el panel recorre las de abajo con la misma curva),
//   - las tarjetas de abajo, que salen DE la pila: empiezan apiladas detrás
//     de la primera, un poco más chicas, y bajan a su sitio en cascada,
//   - las láminas, que se van mientras las tarjetas salen,
//   - la cabecera, que entra desde arriba.
// Abrir rebasa un pelo (OutBack); cerrar, no (OutCubic).

import QtQuick
import Quickshell
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.notifications

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // Las entradas de esta app, de la más nueva a la más vieja.
    property var entries: []

    // El nombre que va en la cabecera ("WhatsApp", "Mensajes · iPhone").
    property string label: ""

    property bool expanded: false

    // El liquid glass de las tarjetas y láminas (ver FloatingSurface).
    property bool liveGlass: false
    property var glassSource: null

    // "hace 5 min" para una entrada: lo da el panel, que tiene el reloj.
    property var ago: function(entry) { return ""; }

    signal toggleRequested()
    signal opened()

    readonly property int count: root.entries.length
    readonly property bool stack: root.count > 1
    readonly property int gap: root.ui.px(8)

    // ── el número que lo mueve todo ──
    property real progress: root.expanded && root.stack ? 1 : 0

    Behavior on progress {
        NumberAnimation {
            duration: root.expanded ? Theme.frame.openDuration : Theme.frame.closeDuration
            easing.type: root.expanded ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: 0.6
        }
    }

    readonly property real headerHeight: root.ui.px(34)

    // Cuánto asoman las láminas debajo de la pila cerrada.
    readonly property int plateStep: root.ui.px(8)
    readonly property int plates: Math.min(2, root.count - 1)

    readonly property real closedHeight: first.height + root.plates * root.plateStep

    // ── cada tarjeta, por su id ──
    //
    // El contenido de una tarjeta se busca por el id de SU notificación,
    // nunca por su lugar en la lista: cuando llegan varias a la vez, el
    // Repeater actualiza los lugares (`index`) un poco después que la lista,
    // y en ese rato una tarjeta con el lugar viejo leía la notificación de
    // otra. El id no cambia nunca.
    readonly property var entryOf: {
        const map = {};
        for (const entry of root.entries)
            map[String(entry.source.id)] = entry;
        return map;
    }

    readonly property var slotOf: {
        const map = {};
        for (let i = 0; i < root.entries.length; ++i)
            map[String(root.entries[i].source.id)] = i;
        return map;
    }

    // ── dónde va cada una abierta: una Column de verdad ──
    //
    // Abierta, la pila es una columna normal: cada tarjeta vive dentro de su
    // "lugar" (un Item del alto de la tarjeta) y la Column los acomoda uno
    // debajo de otro. No hay sumas a mano: antes cada tarjeta sumaba los
    // altos de las de arriba, y con muchas notificaciones a la vez esos altos
    // llegaban tarde o equivocados y las tarjetas se encimaban. La Column
    // mide cuando ya está todo acomodado, texto en varias líneas incluido.
    //
    // Cerrada (y mientras se abre o se cierra), cada tarjeta se corre desde
    // su lugar hasta detrás de la primera: eso lo hace su propio `y` dentro
    // del lugar, con `progress`. La Column no se entera.
    readonly property real stackTop: root.headerHeight + root.gap

    // Dónde está la primera, en el grupo: arriba del todo cerrada, debajo
    // de la cabecera abierta.
    readonly property real firstY: root.stackTop * root.progress

    // Abierta: la cabecera y la columna entera. Si llegan notificaciones con
    // la pila abierta, crece con suavidad (y el panel recorre las de abajo
    // con ella). Al abrir y cerrar no cambia, así que no estorba a
    // `progress`.
    readonly property real openHeight: root.stackTop + slots.height
    property real shownOpenHeight: root.openHeight

    Behavior on shownOpenHeight {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    implicitHeight: root.closedHeight + (root.shownOpenHeight - root.closedHeight) * root.progress

    // ── la cabecera (solo abierta) ──
    Item {
        id: header

        width: parent.width
        height: root.headerHeight

        visible: root.progress > 0.01
        opacity: Math.max(0, Math.min(1, (root.progress - 0.3) / 0.5))
        y: -root.ui.px(10) * (1 - root.progress)

        // Sin el negro del marco detrás, el nombre va en su pastilla de
        // vidrio: encima de una ventana blanca, el texto blanco solo no se
        // leería.
        FloatingSurface {
            liveGlass: root.liveGlass
            glassSource: root.glassSource
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(title.implicitWidth + root.ui.px(24),
                            less.x - root.ui.px(8))
            height: root.ui.px(30)
            radius: height / 2

            Label {
                id: title

                anchors.fill: parent
                anchors.leftMargin: root.ui.px(12)
                anchors.rightMargin: root.ui.px(12)
                verticalAlignment: Text.AlignVCenter
                text: root.label
                color: Theme.glass.content
                font.pixelSize: root.ui.font.large
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
        }

        ChipButton {
            id: less

            anchors.right: clearGroup.left
            anchors.rightMargin: root.ui.px(6)
            anchors.verticalCenter: parent.verticalCenter
            text: "Mostrar menos"
            fill: Theme.glass.floating
            fillHover: Theme.glass.floatingHover
            onClicked: root.toggleRequested()
        }

        // Descarta todas las de esta app.
        GlassCircleButton {
            id: clearGroup

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: root.ui.px(26)
            height: root.ui.px(26)
            icon: Theme.systemIcons.xMark
            iconSize: root.ui.px(12)
            idleColor: Theme.glass.floating
            hoverColor: Theme.glass.floatingHover
            onClicked: {
                const all = root.entries.slice();
                for (let i = 0; i < all.length; ++i)
                    Notifications.dismissEntry(all[i]);
            }
        }
    }

    // ── las láminas de la pila (solo cerrada) ──
    //
    // Van antes que las tarjetas para quedar detrás. Cada una más angosta y
    // más tenue que la de encima, asomando por abajo.
    Repeater {
        model: root.plates

        delegate: FloatingSurface {
            liveGlass: root.liveGlass
            glassSource: root.glassSource
            required property int index

            readonly property int depth: index + 1

            x: root.ui.px(10) * depth
            width: root.width - root.ui.px(20) * depth
            y: root.firstY + first.height - first.radius * 2 + root.plateStep * depth
            height: first.radius * 2
            radius: first.radius
            z: -depth

            // Del mismo material que las tarjetas, cada una más tenue.
            opacity: (1 - 0.25 * depth) * (1 - root.progress)
        }
    }

    // ── las tarjetas ──
    //
    // Abierta, cada una en su lugar de la columna; cerrada, todas detrás de
    // la primera, un poco más chicas y transparentes. La primera es siempre
    // la de arriba (z) y la única que se ve cerrada.
    Column {
        id: slots

        y: root.stackTop
        width: root.width
        spacing: root.gap

        // Cuando entra una nueva arriba, las demás bajan deslizándose a su
        // lugar en vez de saltar. Aquí sí se puede: los lugares miden lo que
        // sus tarjetas y no cambian de alto al abrir o cerrar la pila.
        move: Transition {
            NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: ScriptModel {
                values: root.entries.map(entry => String(entry.source.id))
            }

            delegate: Item {
                id: slot

                required property var modelData
                required property int index

                readonly property string key: String(slot.modelData)
                readonly property int place: root.slotOf[slot.key] ?? slot.index

                width: slots.width
                height: card.height

                // La de arriba, encima de las demás.
                z: slot.place === 0 ? 1 : 0

                onPlaceChanged: {
                    if (slot.place === 0)
                        root.firstCard = card;
                }
                Component.onCompleted: {
                    if (slot.place === 0)
                        root.firstCard = card;
                }
                Component.onDestruction: {
                    if (root.firstCard === card)
                        root.firstCard = null;
                }

                NotificationCard {
                    id: card

                    liveGlass: root.liveGlass
                    glassSource: root.glassSource

                    readonly property var entryNow: root.entryOf[slot.key] ?? null

                    // Cascada: cada tarjeta arranca un poco después que la
                    // anterior.
                    readonly property real lag: Math.min(0.35, slot.place * 0.06)
                    readonly property real p: root.stack
                        ? Math.max(0, Math.min(1.1, (root.progress - card.lag) / (1 - card.lag)))
                        : 0

                    width: slot.width
                    entry: card.entryNow
                    when: root.ago(card.entryNow)

                    // Corrimiento desde su lugar. Abierta (p = 1): 0, en su
                    // lugar. Cerrada (p = 0): hasta donde está la primera.
                    // La primera solo sube a lo alto del grupo cuando se
                    // cierra (deja el espacio de la cabecera).
                    y: slot.place === 0
                       ? -root.stackTop * (1 - root.progress)
                       : (root.firstY - root.stackTop - slot.y) * (1 - card.p)

                    visible: slot.place === 0 || root.progress > 0.01
                    opacity: slot.place === 0 ? 1 : Math.min(1, card.p * 1.4)
                    scale: slot.place === 0 ? 1 : 0.94 + 0.06 * Math.min(1, card.p)
                    transformOrigin: Item.Top

                    // Encima de la pila cerrada, avisa cuántas esconde.
                    moreCount: slot.place === 0 && root.progress < 0.5 ? root.count - 1 : 0

                    onExpandRequested: root.toggleRequested()
                    onOpened: root.opened()
                }
            }
        }
    }

    // La tarjeta de encima de la pila (la más nueva): de ella cuelgan las
    // láminas y de ella salen las demás. La que queda en el lugar 0 se anota
    // aquí sola (al crearse o al recorrerse); si descartas la de arriba, la
    // siguiente pasa a ser la primera. No `itemAt(0)`: QML no vuelve a
    // evaluar una función cuando cambia lo que devuelve.
    property Item firstCard: null
    readonly property Item first: root.firstCard ?? placeholder

    Item {
        id: placeholder

        width: root.width
        height: 0
        property real radius: 0
    }
}
