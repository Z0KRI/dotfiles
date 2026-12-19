pragma Singleton

// El despachador de respuestas. Una notificación respondible trae su canal
// (`replyChannel`): "phone" para SMS/iMessage (BlueFerry) y "whatsapp" para
// WhatsApp (wa-bridge). La isla y la tarjeta no tienen que saber de cuál se
// trata: le piden a Messaging y él manda por donde toca.

import QtQuick
import Quickshell
import qs.domain.phone
import qs.domain.whatsapp

Singleton {
    id: root

    // El canal de la respuesta que está en curso, para proxear `sending` y
    // `lastError` del lado correcto.
    property string activeChannel: ""

    function _isWhats(channel): bool {
        return String(channel || "") === "whatsapp";
    }

    // ¿Se puede responder por este canal ahora mismo?
    function available(channel): bool {
        return root._isWhats(channel) ? WhatsApp.available : Phone.available;
    }

    readonly property bool sending: root._isWhats(root.activeChannel) ? WhatsApp.sending : Phone.sending
    readonly property string lastError: root._isWhats(root.activeChannel) ? WhatsApp.lastError : Phone.lastError

    signal sent(string recipient)

    function reply(channel, name, text): void {
        root.activeChannel = String(channel || "");

        if (root._isWhats(channel))
            WhatsApp.reply(name, text);
        else
            Phone.reply(name, text);
    }

    Connections {
        target: Phone
        function onSent(recipient) { root.sent(recipient); }
    }

    Connections {
        target: WhatsApp
        function onSent(recipient) { root.sent(recipient); }
    }
}
