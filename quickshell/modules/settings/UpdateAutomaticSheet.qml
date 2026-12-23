// La hoja de la ⓘ de "Actualizaciones automáticas", como la de macOS: el
// interruptor y, debajo, lo que se sabe de cómo se busca (de qué rama, cuándo
// fue la última vez y la última que se instaló). Abajo, Aceptar.
//
// El interruptor se aplica en cuanto lo mueves; Aceptar solo cierra.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system

Sheet {
    id: root

    readonly property var last: SoftwareUpdate.lastInstall

    shown: SoftwareUpdate.automaticShown
    cardWidth: root.ui.px(460)
    cardColor: Theme.window.background

    onReturnPressed: SoftwareUpdate.closeAutomatic()
    onEscapePressed: SoftwareUpdate.closeAutomatic()

    // Cerrar Ajustes con la hoja abierta: que no quede "abierta" para la
    // próxima vez.
    Component.onDestruction: SoftwareUpdate.closeAutomatic()

    SettingsGroup {
        ToggleRow {
            title: "Buscar actualizaciones"
            subtitle: "Al encender el equipo y cada 6 horas. Si hay algo te avisa; instalar siempre lo decides tú."
            checked: SoftwareUpdate.autoCheck
            onToggled: SoftwareUpdate.setAutoCheck(!SoftwareUpdate.autoCheck)
        }
    }

    SettingsGroup {
        SettingsRow {
            visible: SoftwareUpdate.branch !== ""
            title: "Rama"
            value: SoftwareUpdate.branch + (SoftwareUpdate.upstream !== ""
                                            ? " · sigue a " + SoftwareUpdate.upstream : "")
        }

        SettingsRow {
            title: "Última búsqueda"
            value: SoftwareUpdate.checkedAt > 0 ? SoftwareUpdate.ago(SoftwareUpdate.checkedAt) : "Nunca"
        }

        SettingsRow {
            visible: root.last !== null
            title: "Última actualización"
            value: root.last ? SoftwareUpdate.ago(root.last.at) + " · "
                               + SoftwareUpdate.plural(root.last.count, "cambio", "cambios") : ""
        }
    }

    PushButton {
        anchors.right: parent.right
        width: root.ui.px(96)
        primary: true
        text: "Aceptar"
        onClicked: SoftwareUpdate.closeAutomatic()
    }
}
