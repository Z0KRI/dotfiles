pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Ajustes › Usuarios y grupos, como en macOS: las cuentas con su ⓘ, los grupos,
// los botones para añadir y el inicio de sesión automático.
//
// La página solo pinta: qué se puede y qué no lo decide Users. Las hojas las
// pone la ventana, y la contraseña la pide la shell (modules/polkit).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system
import qs.domain.users

SettingsPage {
    id: root

    Component.onCompleted: Users.refresh()
    Component.onDestruction: Users.close()

    SettingsGroup {
        visible: Users.users.length === 0

        SettingsRow {
            title: Users.listErrorText !== "" ? "No se pueden ver las cuentas" : "Buscando cuentas…"
            subtitle: Users.listErrorText
        }
    }

    // ── Cuentas ──────────────────────────────────────────────
    SettingsGroup {
        visible: Users.users.length > 0

        Repeater {
            model: Users.users

            PersonRow {
                id: person

                required property var modelData

                picture: person.modelData.picture
                title: person.modelData.title
                subtitle: person.modelData.role + (person.modelData.me ? " · Tú" : "")

                CircleButton {
                    text: "i"
                    onClicked: Users.openUser(person.modelData.name)
                }
            }
        }
    }

    // ── Grupos ───────────────────────────────────────────────
    SettingsGroup {
        visible: Users.groups.length > 0
        header: "Grupos"

        Repeater {
            model: Users.groups

            SettingsRow {
                id: team

                required property var modelData

                glyph: Theme.systemIcons.users
                title: team.modelData.name
                subtitle: team.modelData.members.length === 0 ? "Sin nadie"
                    : team.modelData.members.map(name => Users.titleOf(name)).join(", ")

                CircleButton {
                    text: "i"
                    onClicked: Users.openGroup(team.modelData.name)
                }
            }
        }
    }

    Row {
        visible: Users.users.length > 0
        anchors.right: parent.right
        spacing: root.ui.px(10)

        PushButton {
            enabled: !Users.busy
            text: "Añadir grupo…"
            onClicked: Users.open("group-add")
        }

        PushButton {
            enabled: !Users.busy
            text: "Añadir usuario…"
            onClicked: Users.open("add")
        }
    }

    // ── Inicio automático ────────────────────────────────────
    SettingsGroup {
        visible: Users.canAutologin && Users.users.length > 0
        footer: Users.autologin !== ""
            ? "Quien encienda este equipo entra sin contraseña. Tu llavero se queda cerrado hasta que "
              + "escribas la tuya, y lo que dependa de él (Google Drive cifrado) no arranca antes."
            : ""

        SettingsRow {
            title: "Iniciar sesión automáticamente como"

            PopupButton {
                enabled: !Users.busy
                options: Users.autologinOptions
                current: Users.autologin
                onSelected: value => Users.setAutologin(value)
            }
        }
    }

    // Un cambio hecho desde la página (no desde una hoja) que falló.
    Label {
        visible: Users.error !== "" && Users.sheet === ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: Users.error
        color: Theme.window.destructive
        font.pixelSize: root.ui.window.fontCaption + 1
    }

    CircleButton {
        visible: SoftwareUpdate.source !== ""
        anchors.right: parent.right
        text: "?"
        onClicked: SoftwareUpdate.openReadme("usuarios-y-grupos")
    }
}
