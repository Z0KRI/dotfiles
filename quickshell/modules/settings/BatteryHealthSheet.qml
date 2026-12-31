// La hoja de "Salud de la batería" (el (i) de Ajustes › Batería), como la de
// macOS: estado, capacidad máxima y carga optimizada; y, como Linux sí lo
// dice, los detalles que en el Mac están escondidos en Información del
// sistema (ciclos, capacidad en Wh, modelo). Abajo, Más información… y
// Aceptar.
//
// Carga optimizada no espera a Aceptar: se aplica en cuanto la mueves, como en
// macOS. Pide tu contraseña (pkexec), salvo en las MacBook con charge-limit.py.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.power

Sheet {
    id: root

    shown: BatteryHealth.healthShown
    cardWidth: root.ui.px(520)
    cardColor: Theme.window.background

    onReturnPressed: BatteryHealth.closeHealth()
    onEscapePressed: BatteryHealth.closeHealth()

    Component.onDestruction: BatteryHealth.closeHealth()

    SettingsGroup {
        SettingsRow {
            title: "Estado de la batería"
            subtitle: "Las baterías, como todas las recargables, son componentes que se "
                      + "desgastan y pierden capacidad con el uso."
            value: BatteryHealth.healthStatus
        }

        SettingsRow {
            title: "Capacidad máxima"
            subtitle: "La capacidad de hoy comparada con la que tenía nueva. Una capacidad "
                      + "más baja significa menos horas entre carga y carga."
            value: BatteryHealth.healthPercent >= 0 ? BatteryHealth.healthPercent + " %" : "No disponible"
        }
    }

    SettingsGroup {
        visible: BatteryHealth.optimizedSupported

        ToggleRow {
            title: "Carga optimizada de la batería"
            subtitle: "Detiene la carga en 80 % para que la batería se desgaste menos. "
                      + (BatteryHealth.fullOnceSupported
                         ? "Mientras tanto, el equipo funciona con el cargador."
                         : "Desactívala cuando necesites la carga completa. Pide tu contraseña.")
            enabled: !BatteryHealth.applying
            checked: BatteryHealth.optimized
            onToggled: BatteryHealth.setOptimized(!BatteryHealth.optimized)
        }

        ToggleRow {
            visible: BatteryHealth.fullOnceSupported && BatteryHealth.optimized
            title: "Cargar al 100 % esta vez"
            subtitle: "Para cuando vayas a salir. Al desenchufarla vuelve sola a 80 %."
            enabled: !BatteryHealth.applying
            checked: BatteryHealth.fullOnce
            onToggled: BatteryHealth.setFullOnce(!BatteryHealth.fullOnce)
        }
    }

    Label {
        visible: BatteryHealth.error !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: BatteryHealth.error
        color: Theme.window.destructive
        font.pixelSize: root.ui.window.fontCaption
    }

    // Lo que macOS no enseña aquí y Linux sí sabe. Cada fila solo si el
    // equipo lo publica.
    SettingsGroup {
        SettingsRow {
            visible: BatteryHealth.cycles >= 0
            title: "Ciclos de carga"
            value: String(BatteryHealth.cycles)
        }

        SettingsRow {
            visible: BatteryHealth.energyDesign > 0
            title: "Capacidad"
            value: BatteryHealth.energyFull.toFixed(1) + " Wh de " + BatteryHealth.energyDesign.toFixed(1) + " Wh"
        }

        SettingsRow {
            visible: BatteryHealth.model !== ""
            title: "Batería"
            value: BatteryHealth.model + (BatteryHealth.technology !== "" ? " · " + BatteryHealth.technology : "")
        }
    }

    Item {
        width: parent.width
        height: done.height

        PushButton {
            anchors.left: parent.left
            text: "Más información…"
            onClicked: BatteryHealth.openHelp()
        }

        PushButton {
            id: done

            anchors.right: parent.right
            width: root.ui.px(96)
            primary: true
            text: "Aceptar"
            onClicked: BatteryHealth.closeHealth()
        }
    }
}
