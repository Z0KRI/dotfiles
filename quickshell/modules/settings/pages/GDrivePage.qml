// Ajustes › Cuentas de internet › una cuenta de Google Drive: su estado, su
// carpeta, su espacio y Desvincular. No hay interruptor a propósito: conectada
// quiere decir montada. Cuál es lo dice GDrive.current.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.gdrive

SettingsPage {
    id: root

    Component.onCompleted: GDrive.watch()
    Component.onDestruction: GDrive.unwatch()

    readonly property var account: GDrive.current

    SettingsHero {
        icon: Theme.systemIcons.externalDrive
        tint: Theme.window.tiles.green
        title: root.account?.name ?? "Google Drive"
        description: root.account
            ? "Tus archivos se bajan al abrirlos y lo que guardas se sube solo."
            : "No hay ninguna cuenta conectada. Agrégala en Cuentas de internet."
    }

    SettingsGroup {
        visible: root.account !== null

        SettingsRow {
            glyph: Theme.systemIcons.globe
            title: "Estado"
            value: root.account?.status ?? ""

            PushButton {
                visible: (root.account?.fix ?? "") !== ""
                enabled: !GDrive.busy
                text: root.account?.fix === "signin" ? "Iniciar sesión" : "Montar"
                onClicked: GDrive.repair(root.account)
            }
        }

        SettingsRow {
            glyph: Theme.systemIcons.taildrop.folder
            title: "Carpeta"
            subtitle: root.account?.folder ?? ""

            PushButton {
                visible: root.account?.on ?? false
                text: "Abrir"
                onClicked: GDrive.open(root.account)
            }
        }

        SettingsRow {
            visible: (root.account?.usageText ?? "") !== ""
            glyph: Theme.systemIcons.internalDrive
            title: "Espacio usado"
            value: root.account?.usageText ?? ""
        }
    }

    SettingsGroup {
        visible: root.account !== null
        footer: "Quita la cuenta de este equipo. No se borra nada de tu Drive."

        SettingsRow {
            title: "Desvincular cuenta"
            subtitle: GDrive.problem.remote === root.account?.remote ? GDrive.problem.text : ""
            dot: subtitle !== "" ? "#ff453a" : "transparent"

            PushButton {
                enabled: !GDrive.busy
                destructive: true
                text: GDrive.busy ? "Espera…" : "Desvincular…"
                onClicked: GDrive.askRemove(root.account)
            }
        }
    }
}
