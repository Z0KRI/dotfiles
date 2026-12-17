// Ajustes › General, como en macOS: arriba la tarjeta con el engrane y qué
// hay aquí, y abajo las secciones que viven dentro (Acerca de y
// Actualización de software). Cada fila lleva a su página; el botón ‹ de la
// barra regresa aquí.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.settings
import qs.domain.system

SettingsPage {
    id: root

    // ── La tarjeta de arriba ─────────────────────────────────
    Rectangle {
        width: parent.width
        height: hero.implicitHeight + root.ui.px(48)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Column {
            id: hero

            anchors.centerIn: parent
            width: parent.width - root.ui.px(64)
            spacing: root.ui.px(10)

            SymbolTile {
                anchors.horizontalCenter: parent.horizontalCenter
                size: root.ui.px(64)
                icon: Theme.systemIcons.settings
                tint: Theme.window.tiles.gray
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "General"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontHero
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Administra lo general de tu equipo, como las actualizaciones de tus "
                      + "dotfiles y los datos del equipo."
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontBody
            }
        }
    }

    // ── Lo que vive dentro ───────────────────────────────────
    SettingsGroup {
        SettingsRow {
            icon: Theme.systemIcons.laptop
            tint: Theme.window.tiles.gray
            title: "Acerca de"
            navigates: true
            onActivated: SettingsControl.go("about")
        }

        SettingsRow {
            icon: Theme.systemIcons.softwareUpdate
            tint: Theme.window.tiles.gray
            title: "Actualización de software"
            navigates: true
            onActivated: SettingsControl.go("update")

            CountBadge {
                visible: SoftwareUpdate.available
                count: 1
            }
        }
    }
}
