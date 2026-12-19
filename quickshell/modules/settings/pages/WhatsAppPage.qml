// Ajustes › WhatsApp: vincular esta computadora como un dispositivo de WhatsApp
// (wa-bridge, con whatsmeow) para responder desde la isla.
//
// A diferencia del iPhone, aquí no hay un iPhone cerca: la PC se vincula como
// su propio dispositivo (igual que WhatsApp Web), escaneando un QR una vez.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.whatsapp

SettingsPage {
    id: root

    // Al abrir, preguntamos estado y QR. Mientras no esté vinculado, repreguntamos
    // cada par de segundos para que el QR aparezca y para enterarnos en cuanto lo
    // escaneas.
    Component.onCompleted: {
        if (WhatsApp.available || !WhatsApp.statusKnown)
            WhatsApp.refreshStatus();
        WhatsApp.refreshQR();
    }

    Timer {
        interval: 2000
        repeat: true
        running: !WhatsApp.paired
        onTriggered: {
            WhatsApp.refreshStatus();
            WhatsApp.refreshQR();
        }
    }

    SettingsHero {
        icon: Theme.systemIcons.send
        tint: "#25d366"
        title: "WhatsApp"
        description: "Vincula esta computadora como un dispositivo de WhatsApp para "
                     + "responder mensajes desde la isla, sin pasar por el iPhone."
    }

    // ── no está instalado wa-bridge ──
    SettingsGroup {
        visible: !WhatsApp.installed
        header: "Falta instalar wa-bridge"
        footer: "wa-bridge está en la carpeta wa-bridge/ de tus dotfiles. Necesita Go "
                + "(pacman -S go). La primera compilación baja las dependencias de "
                + "whatsmeow, así que tarda un poco."

        SettingsRow {
            glyph: Theme.systemIcons.softwareUpdate
            title: "Compilar e instalar"
            subtitle: "cd wa-bridge && ./build.sh"
        }

        SettingsRow {
            glyph: Theme.systemIcons.phoneCall
            title: "Arrancar el servicio"
            subtitle: "systemctl --user enable --now wa-bridge"
        }
    }

    // ── estado ──
    SettingsGroup {
        visible: WhatsApp.installed

        SettingsRow {
            glyph: Theme.systemIcons.send
            title: "Estado"
            value: {
                if (!WhatsApp.statusKnown)
                    return "…";
                if (!WhatsApp.paired)
                    return "Sin vincular";
                return WhatsApp.connected ? "Conectado" : "Vinculado (desconectado)";
            }
        }

        SettingsRow {
            visible: WhatsApp.paired && WhatsApp.accountName !== ""
            glyph: Theme.systemIcons.user
            title: "Cuenta"
            value: WhatsApp.accountName
        }

        SettingsRow {
            glyph: Theme.systemIcons.phoneCall
            title: "Responder desde la isla"
            subtitle: WhatsApp.available
                ? "Escribe la respuesta en la notificación de WhatsApp."
                : "Se activa al vincular esta computadora."
            value: WhatsApp.available ? "Disponible" : "No disponible"
        }
    }

    // ── vincular (QR) ──
    SettingsGroup {
        visible: WhatsApp.installed && !WhatsApp.paired
        header: "Vincular esta computadora"
        footer: "En el iPhone: WhatsApp › Ajustes › Dispositivos vinculados › Vincular un "
                + "dispositivo, y escanea el código. La vinculación queda guardada."

        // El QR, centrado y sobre blanco (un QR se lee mejor así).
        Item {
            width: parent.width
            height: WhatsApp.qrState === "waiting" ? root.ui.px(236) : qrHint.height

            Rectangle {
                visible: WhatsApp.qrState === "waiting" && WhatsApp.qrPng !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.ui.px(220)
                height: width
                radius: root.ui.px(12)
                color: "white"

                Image {
                    anchors.centerIn: parent
                    width: root.ui.px(196)
                    height: width
                    smooth: false
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    source: WhatsApp.qrPng !== "" ? ("file://" + WhatsApp.qrPng) : ""
                }
            }

            Label {
                id: qrHint
                visible: WhatsApp.qrState !== "waiting" || WhatsApp.qrPng === ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
                text: WhatsApp.qrState === "paired"
                    ? "Ya está vinculada."
                    : "Generando el código… (si no aparece, revisa que el servicio esté corriendo: systemctl --user status wa-bridge)"
            }
        }

        SettingsRow {
            glyph: Theme.systemIcons.softwareUpdate
            title: "Actualizar código"
            subtitle: "También puedes escanearlo desde la terminal: wa-bridge pair"

            PushButton {
                text: "Actualizar"
                onClicked: WhatsApp.refreshQR()
            }
        }
    }

    // ── aviso ──
    SettingsGroup {
        visible: WhatsApp.installed
        footer: "wa-bridge usa whatsmeow, un cliente no oficial. Vincularlo va contra los "
                + "Términos de WhatsApp y existe un riesgo (normalmente bajo) de que "
                + "bloqueen el número. Lo usas bajo tu propio criterio."
    }
}
