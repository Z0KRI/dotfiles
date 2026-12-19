// Una notificación del historial, como tarjeta del panel lateral.
//
//   arriba    el símbolo de la app en un círculo, "App · iPhone" y hace cuánto
//             llegó (al pasar el mouse, una × para descartarla)
//   en medio  quién escribe y el mensaje
//   abajo     responder, solo en los mensajes del iPhone (SMS / iMessage)
//
// Tocarla hace su acción "default" (abrir la conversación, la app) y avisa con
// `opened`, para que el panel se cierre como en macOS. Las que no tienen esa
// acción no hacen nada al tocarlas.
//
// La tarjeta NO guarda la entrada: recibe `entry` ya resuelta por el panel.
// Así, si la app reemplaza el texto de su notificación, la tarjeta se
// actualiza sin volver a crearse (y sin perder lo que llevas escrito).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.notifications
import qs.domain.phone

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property var entry: null

    // "hace 5 min". Lo calcula el panel con su reloj.
    property string when: ""

    signal opened()

    // Cuántas más hay DEBAJO de esta en su pila (la pila cerrada de una app).
    // Con más de 0, la tarjeta dice "N notificaciones más" y tocarla
    // despliega la pila en vez de abrir la notificación.
    property int moreCount: 0
    signal expandRequested()

    readonly property bool hasEntry: root.entry !== null

    // El círculo del símbolo: verde para Mensajes y rojo para las llamadas,
    // como en el iPhone; gris para los avisos del teléfono; para lo demás, el
    // color de la marca (AppGlyphs) o, si la app no está en la tabla, el
    // mismo blanco tenue de los mosaicos.
    // Un navegador no pinta su marca en la notificación: va el fondo gris y el
    // icono que trae la propia notificación.
    readonly property bool branded: root.entry !== null && !AppGlyphs.isBrowser(root.entry.appName)
    readonly property string brand: root.branded ? AppGlyphs.tintForApp(root.entry.appName) : ""

    readonly property color tint: {
        switch (root.entry ? root.entry.kind : "") {
        case "phone-message": return Theme.accents.green.dark;
        case "missed-call":
        case "call": return Theme.accents.red.dark;
        case "phone-battery": return "#636366";
        default: return root.brand !== "" ? root.brand : Theme.glass.tileHover;
        }
    }

    // El símbolo encima: blanco, salvo los logos de color (AppGlyphs.ink).
    readonly property color glyphInk: {
        switch (root.entry ? root.entry.kind : "") {
        case "phone-message":
        case "missed-call":
        case "call":
        case "phone-battery": return "#ffffff";
        default: return root.entry ? AppGlyphs.inkForApp(root.entry.appName) : "#ffffff";
        }
    }

    readonly property string picture: root.entry ? String(root.entry.image || "") : ""
    readonly property string appIcon: root.entry ? String(root.entry.icon || "") : ""

    readonly property string source: {
        if (!root.entry)
            return "";
        const app = String(root.entry.appName || "");
        return root.entry.fromPhone && app !== "iPhone" ? app + " · iPhone" : app;
    }

    // Quién escribe. Si no hay nadie detrás (un aviso del sistema), el título
    // es el mismo nombre de la app y no se repite.
    readonly property string headline: {
        if (!root.entry)
            return "";
        const title = String(root.entry.title || "");
        return title === String(root.entry.appName || "") ? "" : title;
    }

    readonly property string message: root.entry ? String(root.entry.message || "").trim() : ""

    readonly property bool canReply: root.hasEntry && !!root.entry.replyable && Phone.available

    readonly property int lead: 34   // del borde al texto: el círculo y su aire

    implicitHeight: body.implicitHeight + root.ui.px(24)
    radius: root.ui.px(20)
    // Flota sola, sin el negro del marco detrás: trae su propio fondo.
    color: hover.hovered ? Theme.glass.floatingHover : Theme.glass.floating
    border.width: 1
    border.color: Theme.glass.floatingEdge

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    HoverHandler {
        id: hover
    }

    // El fondo de la tarjeta: tocarla la abre. Va primero para quedar debajo:
    // el campo de respuesta y los botones se llevan sus clics antes.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.moreCount > 0)
                root.expandRequested();
            else if (Notifications.openEntry(root.entry))
                root.opened();
        }
    }

    Column {
        id: body

        x: root.ui.px(12)
        y: root.ui.px(12)
        width: parent.width - root.ui.px(12) - root.ui.px(14)
        spacing: root.ui.px(8)

        // ── Arriba: la app y la hora ──
        Item {
            width: parent.width
            height: root.ui.px(26)

            CoverArt {
                id: badge

                width: root.ui.px(26)
                height: root.ui.px(26)
                radius: root.ui.px(13)
                color: root.tint

                source: root.picture
                appImage: root.branded ? AppGlyphs.iconSource(root.entry.appName) : ""
                icon: root.appIcon
                iconScale: 0.7
                glyph: root.entry ? String(root.entry.glyph || "") : ""
                glyphFamily: root.entry ? String(root.entry.glyphFamily || "") : ""
                glyphSize: root.ui.px(12)
                glyphColor: root.glyphInk
            }

            Label {
                anchors.left: badge.right
                anchors.leftMargin: root.ui.px(8)
                anchors.right: corner.left
                anchors.rightMargin: root.ui.px(8)
                anchors.verticalCenter: parent.verticalCenter
                text: root.source
                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.text(12)
            }

            // La hora, o la × mientras el mouse está encima.
            Item {
                id: corner

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(timeLabel.implicitWidth, root.ui.px(22))
                height: root.ui.px(22)

                Label {
                    id: timeLabel

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !hover.hovered
                    text: root.when
                    color: Theme.glass.contentMuted
                    font.pixelSize: root.ui.text(11)
                }

                // Más marcada que una × suelta: va sobre la tarjeta, que ya es
                // un tile.
                GlassCircleButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: hover.hovered
                    width: root.ui.px(22)
                    height: root.ui.px(22)
                    icon: Theme.systemIcons.xMark
                    iconSize: root.ui.px(11)
                    idleColor: Qt.rgba(1, 1, 1, 0.16)
                    hoverColor: Qt.rgba(1, 1, 1, 0.26)
                    onClicked: Notifications.dismissEntry(root.entry)
                }
            }
        }

        // ── En medio: quién y qué ──
        Column {
            x: root.lead
            width: parent.width - root.lead
            spacing: root.ui.px(2)

            Label {
                width: parent.width
                visible: text !== ""
                text: root.headline
                color: Theme.glass.content
                font.pixelSize: root.ui.text(13)
                font.weight: Font.DemiBold
            }

            Label {
                width: parent.width
                visible: text !== ""
                text: root.message
                color: Qt.rgba(1, 1, 1, 0.85)
                font.pixelSize: root.ui.text(13)
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
            }

            // En la pila cerrada: cuántas más esconde.
            Label {
                width: parent.width
                visible: root.moreCount > 0
                topPadding: root.ui.px(2)
                text: root.moreCount === 1 ? "1 notificación más"
                                           : root.moreCount + " notificaciones más"
                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.text(12)
            }
        }

        // ── Abajo: responder ──
        //
        // Lo mismo que en la isla: BlueFerry busca la conversación por el
        // nombre de quien escribe y manda ahí. Enter manda.
        Item {
            id: composer

            x: root.lead
            width: parent.width - root.lead
            height: root.ui.px(30)
            visible: root.canReply

            // Esta tarjeta mandó algo y espera la respuesta del puente.
            property bool asked: false

            function send(): void {
                const text = field.text.trim();
                if (text.length === 0 || Phone.sending)
                    return;

                composer.asked = true;
                Phone.reply(root.entry.title, text);
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: sendButton.left
                anchors.rightMargin: root.ui.px(6)
                height: parent.height
                radius: height / 2
                color: Qt.rgba(0, 0, 0, 0.35)
                border.width: 1
                border.color: field.activeFocus ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.14)

                TextInput {
                    id: field

                    anchors.left: parent.left
                    anchors.leftMargin: root.ui.px(12)
                    anchors.right: parent.right
                    anchors.rightMargin: root.ui.px(12)
                    anchors.verticalCenter: parent.verticalCenter

                    color: Theme.glass.content
                    font.family: Theme.font.ui
                    font.pixelSize: root.ui.text(12)
                    clip: true
                    selectByMouse: true
                    inputMethodHints: Qt.ImhNoPredictiveText

                    onAccepted: composer.send()

                    // Esc suelta el campo: el teclado vuelve a tu ventana en
                    // cuanto mueves el foco (la ventana del marco lo pide
                    // solo al hacer clic).
                    Keys.onEscapePressed: field.focus = false

                    Label {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: field.text.length === 0 && !field.activeFocus
                        text: "Responder…"
                        color: Theme.glass.contentMuted
                        font.pixelSize: root.ui.text(12)
                    }
                }
            }

            GlassCircleButton {
                id: sendButton

                readonly property bool ready: field.text.trim().length > 0 && !Phone.sending

                anchors.right: parent.right
                width: root.ui.px(30)
                height: root.ui.px(30)
                enabled: sendButton.ready
                icon: Phone.sending && composer.asked ? Theme.systemIcons.sending : Theme.systemIcons.send
                iconSize: root.ui.px(14)
                idleColor: sendButton.ready ? Theme.colors.accent : Theme.glass.tile
                hoverColor: sendButton.idleColor
                onClicked: composer.send()
            }

            Connections {
                target: Phone
                enabled: composer.asked

                // Ya respondiste: la tarjeta sobra, igual que en la isla.
                function onSent(recipient) {
                    composer.asked = false;
                    field.text = "";
                    Notifications.dismissEntry(root.entry);
                }
            }
        }

        // Si no se pudo mandar, debajo del campo.
        Label {
            x: root.lead
            width: parent.width - root.lead
            visible: composer.visible && composer.asked && !Phone.sending && Phone.lastError.length > 0
            text: Phone.lastError
            color: Theme.glass.destructive
            font.pixelSize: root.ui.text(11)
            wrapMode: Text.Wrap
        }
    }
}
