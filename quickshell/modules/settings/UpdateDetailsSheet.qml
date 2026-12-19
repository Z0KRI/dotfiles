pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// "Más información…" de Actualización de software: los commits que llegan,
// del más nuevo al más viejo, y qué va a pasar al instalar. Abajo, Cerrar y
// Actualizar ahora.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system

Sheet {
    id: root

    shown: SoftwareUpdate.detailsShown
    cardWidth: root.ui.px(480)
    cardColor: Theme.window.background

    onReturnPressed: SoftwareUpdate.install()
    onEscapePressed: SoftwareUpdate.closeDetails()

    // Cerrar Ajustes con la hoja abierta: que no quede "abierta" para la
    // próxima vez.
    Component.onDestruction: SoftwareUpdate.closeDetails()

    Row {
        width: parent.width
        spacing: root.ui.px(12)

        SymbolTile {
            id: tile

            size: root.ui.px(36)
            icon: Theme.systemIcons.softwareUpdate
            tint: Theme.window.tiles.blue
        }

        Column {
            width: parent.width - tile.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.ui.px(2)

            Label {
                width: parent.width
                text: "Dotfiles · " + SoftwareUpdate.plural(SoftwareUpdate.behind, "cambio nuevo", "cambios nuevos")
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                text: SoftwareUpdate.current + " → " + SoftwareUpdate.latest + " · " + SoftwareUpdate.upstream
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption + 1
            }
        }
    }

    // Los commits. Con muchos, la lista se desplaza en vez de crecer.
    SettingsGroup {
        ScrollList {
            maxHeight: root.ui.px(300)
            contentColor: Theme.window.text
            spacing: 0

            Repeater {
                model: SoftwareUpdate.commits

                SettingsRow {
                    id: commit

                    required property var modelData

                    title: commit.modelData.subject
                    subtitle: commit.modelData.hash + " · " + commit.modelData.author
                              + " · " + SoftwareUpdate.ago(commit.modelData.date)
                }
            }
        }
    }

    Label {
        visible: SoftwareUpdate.behind > SoftwareUpdate.commits.length
        width: parent.width
        text: "…y " + (SoftwareUpdate.behind - SoftwareUpdate.commits.length) + " más antiguos."
        color: Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption
    }

    Label {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Al actualizar: " + SoftwareUpdate.effects.join(" ")
        color: Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption + 1
    }

    Item {
        width: 1
        height: root.ui.px(2)
    }

    Row {
        anchors.right: parent.right
        spacing: root.ui.px(10)

        PushButton {
            width: root.ui.px(96)
            text: "Cerrar"
            onClicked: SoftwareUpdate.closeDetails()
        }

        PushButton {
            width: root.ui.px(140)
            primary: true
            enabled: SoftwareUpdate.canInstall
            text: "Actualizar ahora"
            onClicked: SoftwareUpdate.install()
        }
    }
}
