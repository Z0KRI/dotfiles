// Ajustes › Cuentas de internet, como en macOS: todo lo que tienes vinculado a
// este equipo, en una sola lista. Cada fila lleva a su detalle.
//
//   Google Drive   una fila por cuenta (domain/gdrive/GDrive.qml)
//   Tailscale      la cuenta de tu Taildrop; su detalle es esa página
//   CLI de IA      Claude, ChatGPT o Gemini, los que tengan sesión. Solo se
//                  ven: la sesión se abre y se cierra en cada CLI
//
// Nunca se enseñan contraseñas ni tokens: la shell no los conoce.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.ai
import qs.domain.gdrive
import qs.domain.settings
import qs.domain.taildrop

SettingsPage {
    id: root

    Component.onCompleted: {
        GDrive.watch();
        Taildrop.watch();
        AiUsage.watch();
    }
    Component.onDestruction: {
        GDrive.unwatch();
        Taildrop.unwatch();
        AiUsage.unwatch();
    }

    readonly property var dots: ({ ok: "#30d158", busy: "#ffcc00", problem: "#ff453a", off: "#8e8e93" })

    SettingsHero {
        icon: Theme.systemIcons.user
        tint: Theme.window.tiles.blue
        title: "Cuentas de internet"
        description: "Las cuentas vinculadas a este equipo."
    }

    SettingsGroup {
        header: "Google Drive"
        footer: GDrive.locked ? "Tu llavero está cerrado: ábrelo para ver tus cuentas."
            : !GDrive.installed ? "Falta rclone, el programa que conecta con Drive." : ""

        SettingsRow {
            visible: GDrive.accounts.length === 0
            glyph: Theme.systemIcons.externalDrive
            title: GDrive.loaded ? "Ninguna cuenta" : "Buscando…"
        }

        Repeater {
            model: GDrive.accounts

            SettingsRow {
                required property var modelData

                icon: Theme.systemIcons.externalDrive
                tint: Theme.window.tiles.green
                title: modelData.name
                subtitle: modelData.status + (modelData.usageText !== "" ? " · " + modelData.usageText : "")
                dot: root.dots[modelData.level]
                navigates: true
                onActivated: {
                    GDrive.selected = modelData.remote;
                    SettingsControl.go("gdrive");
                }
            }
        }
    }

    // Como en macOS: el botón y, al lado, la ayuda con los pasos.
    Row {
        anchors.right: parent.right
        spacing: root.ui.px(10)

        // Sin rclone no hay cuentas que añadir: primero se instala.
        PushButton {
            visible: !GDrive.installed
            anchors.verticalCenter: parent.verticalCenter
            text: "Instalar…"
            onClicked: SettingsControl.go("update")
        }

        PushButton {
            visible: GDrive.installed
            anchors.verticalCenter: parent.verticalCenter
            // Hasta saber qué cuentas hay, no se sabe qué pedir en la hoja.
            enabled: GDrive.loaded && GDrive.installed && !GDrive.locked && !GDrive.busy
            text: "Añadir cuenta…"
            onClicked: GDrive.startAdd()
        }

        CircleButton {
            anchors.verticalCenter: parent.verticalCenter
            text: "?"
            onClicked: GDrive.openGuide()
        }
    }

    SettingsGroup {
        visible: Taildrop.installed
        header: "Tus dispositivos"

        SettingsRow {
            icon: Theme.systemIcons.taildrop.icon
            tint: Theme.window.tiles.blue
            title: Taildrop.accountName !== "" ? Taildrop.accountName : "Tailscale"
            subtitle: "Tailscale · " + (Taildrop.problem !== "" ? Taildrop.problem : "Conectada")
            dot: Taildrop.problem !== "" ? root.dots.problem : root.dots.ok
            navigates: true
            onActivated: SettingsControl.go("taildrop")
        }
    }

    SettingsGroup {
        visible: AiUsage.clis.length > 0
        header: "Inteligencia artificial"
        footer: "La sesión de cada una se abre y se cierra en su propia terminal."

        Repeater {
            model: AiUsage.clis

            SettingsRow {
                required property var modelData

                icon: Theme.systemIcons.globe
                tint: Theme.window.tiles.orange
                title: modelData.name
                subtitle: "Sesión iniciada"
                dot: root.dots.ok
                value: modelData.percent + " % usado"
            }
        }
    }
}
