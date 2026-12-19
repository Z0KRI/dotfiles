pragma Singleton

// Las reglas de WhatsApp: qué se puede responder y cómo. Gemelo de Phone, pero
// hablando con wa-bridge.
//
// Igual que con el teléfono, la notificación trae el NOMBRE de quien escribe,
// no el JID (la clave real). Así que se pide la lista de chats, se busca el que
// coincide por nombre y se manda ahí.
//
// Los grupos no se responden desde la isla (mismo criterio que Phone): hay que
// estar seguro de a quién le llega, y eso no se decide en 32 píxeles de alto.

import QtQuick
import Quickshell
import qs.data.whatsapp

Singleton {
    id: root

    // Para responder hace falta estar instalado Y vinculado. `paired` se sabe
    // tras la primera consulta de estado (abajo).
    readonly property bool available: WaBridge.installed && root.paired

    // Estado de la vinculación (lo usa Ajustes › WhatsApp y el guardado de
    // reply).
    property bool statusKnown: false
    property bool paired: false
    property bool connected: false
    property string accountName: ""
    property string accountJid: ""

    // El QR para vincular.
    property string qrState: ""     // "paired" | "waiting" | "unavailable"
    property string qrCode: ""
    property string qrPng: ""

    property string lastError: ""
    property bool sending: false

    signal sent(string recipient)

    // En cuanto sabemos que wa-bridge está instalado, preguntamos si ya está
    // vinculado, para poder ofrecer (o no) responder sin abrir Ajustes.
    Connections {
        target: WaBridge
        function onInstalledChanged() {
            if (WaBridge.installed)
                root.refreshStatus();
        }
    }

    // ── responder ─────────────────────────────────────────────────
    //
    // `name` es el remitente tal y como lo pintó la notificación.
    function reply(name, text): void {
        const body = String(text || "").trim();
        const who = String(name || "").trim();

        if (body.length === 0 || who.length === 0)
            return;

        root.lastError = "";
        root.sending = true;

        WaBridge.call("threads", { limit: 30 },
            function (threads) { root._withThreads(who, body, threads); },
            function (message) { root._fail(message); });
    }

    function _withThreads(who, body, threads): void {
        const thread = root._match(who, threads);

        if (!thread) {
            root._fail("no encuentro el chat de " + who);
            return;
        }

        if (thread.is_group) {
            root._fail("responder a un grupo se hace en WhatsApp");
            return;
        }

        WaBridge.call("send", { jid: thread.key, text: body },
            function (result) {
                root.sending = false;
                root.sent(who);
            },
            function (message) { root._fail(message); });
    }

    // Primero exacto, luego sin distinguir mayúsculas. (WhatsApp resuelve el
    // nombre desde tus contactos, así que no hace falta cotejar por número como
    // en el teléfono.)
    function _match(who, threads): var {
        const list = threads || [];
        const target = who.toLowerCase();

        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].name === who)
                return list[i];
        }

        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].name || "").toLowerCase() === target)
                return list[i];
        }

        return null;
    }

    function _fail(message): void {
        root.sending = false;
        root.lastError = String(message || "");
    }

    // ── vinculación ───────────────────────────────────────────────

    function refreshStatus(): void {
        WaBridge.call("status", {},
            function (status) {
                root.statusKnown = true;
                root.paired = status.paired === true;
                root.connected = status.connected === true;
                root.accountName = String(status.name || "");
                root.accountJid = String(status.jid || "");
            },
            function (message) {
                root.statusKnown = false;
                root.lastError = String(message || "");
            });
    }

    function refreshQR(): void {
        WaBridge.call("qr", {},
            function (qr) {
                root.qrState = String(qr.state || "");
                root.qrCode = String(qr.code || "");
                root.qrPng = String(qr.png || "");
                if (root.qrState === "paired")
                    root.refreshStatus();
            },
            function (message) { root.lastError = String(message || ""); });
    }
}
