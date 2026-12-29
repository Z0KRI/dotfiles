// Ajustes › Barra de menús: cuándo se ocultan las pestañas del marco, en qué
// escritorios nunca, y qué muestran (la app activa, el porcentaje de batería
// y el reloj).

import QtQuick
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.desktop
import qs.domain.status
import qs.domain.time

SettingsPage {
    id: root

    readonly property var hideOptions: [
        { value: "always", label: "Siempre" },
        { value: "fullscreen", label: "Pantalla completa" },
        { value: "never", label: "Nunca" }
    ]

    readonly property string hideNote: {
        if (BarVisibility.mode === "always")
            return "Las pestañas se guardan en el marco y salen como barra al acercar el mouse "
                 + "al borde de arriba. No empujan las ventanas; el marco sí.";
        if (BarVisibility.mode === "fullscreen")
            return "Se ocultan solo cuando una app está en pantalla completa (ahí el marco se va).";
        return "Siempre visibles, también sobre las apps en pantalla completa.";
    }

    SettingsGroup {
        footer: root.hideNote

        SettingsRow {
            title: "Ocultar automáticamente"

            SegmentedControl {
                options: root.hideOptions
                current: BarVisibility.mode
                onSelected: value => BarVisibility.setMode(value)
            }
        }

        SettingsRow {
            title: "Escritorios fijos"
            subtitle: "En estos la barra nunca se oculta."
            enabled: BarVisibility.mode !== "never"

            Row {
                spacing: root.ui.px(4)

                Repeater {
                    model: 10

                    ToggleChip {
                        required property int index

                        text: String(index + 1)
                        checked: BarVisibility.isPinnedWorkspace(index + 1)
                        onToggled: BarVisibility.togglePinned(index + 1)
                    }
                }
            }
        }
    }

    SettingsGroup {
        header: "Contenido"

        ToggleRow {
            title: "Mostrar la app activa"
            subtitle: "El nombre de la ventana enfocada, junto al logo de Arch."
            checked: BarVisibility.showActiveApp
            onToggled: BarVisibility.setShowActiveApp(!BarVisibility.showActiveApp)
        }

        // Solo en una computadora con batería: en el escritorio no hay nada
        // que mostrar. Como en macOS: mostrar la batería y, si se ve, su
        // porcentaje.
        ToggleRow {
            visible: BarStatus.hasBattery
            title: "Mostrar la batería"
            subtitle: "El ícono de la batería, a la izquierda de la fecha."
            checked: BarStatus.batteryEnabled
            onToggled: BarStatus.setShowBattery(!BarStatus.batteryEnabled)
        }

        ToggleRow {
            visible: BarStatus.hasBattery
            enabled: BarStatus.batteryEnabled
            title: "Mostrar el porcentaje"
            subtitle: "Junto al ícono de la batería."
            checked: BarStatus.showBatteryPercent
            onToggled: BarStatus.setShowBatteryPercent(!BarStatus.showBatteryPercent)
        }

        // Solo si esta computadora tiene con qué conectarse.
        ToggleRow {
            visible: BarStatus.hasNetwork
            title: "Mostrar la red"
            subtitle: "Por dónde te llega el internet: cable o Wi-Fi."
            checked: BarStatus.networkEnabled
            onToggled: BarStatus.setShowNetwork(!BarStatus.networkEnabled)
        }

        ToggleRow {
            title: "Mostrar los AirPods"
            subtitle: "Solo mientras están conectados. Abre su panel en el Centro de control."
            checked: BarStatus.airpodsEnabled
            onToggled: BarStatus.setShowAirPods(!BarStatus.airpodsEnabled)
        }

        ToggleRow {
            title: "Mostrar Spotlight"
            subtitle: "La lupa de búsqueda. El atajo sigue funcionando aunque la ocultes."
            checked: BarVisibility.showSpotlight
            onToggled: BarVisibility.setShowSpotlight(!BarVisibility.showSpotlight)
        }
    }

    SettingsGroup {
        header: "Reloj"

        ToggleRow {
            title: "Mostrar el reloj"
            subtitle: "La fecha y la hora, al final de la pestaña derecha. Abre el centro de notificaciones."
            checked: BarVisibility.showClock
            onToggled: BarVisibility.setShowClock(!BarVisibility.showClock)
        }

        ToggleRow {
            enabled: BarVisibility.showClock
            title: "Mostrar la fecha"
            checked: Clock.showDate
            onToggled: Clock.setShowDate(!Clock.showDate)
        }

        ToggleRow {
            title: "Formato de 24 horas"
            checked: !Clock.twelveHour
            onToggled: Clock.setTwelveHour(!Clock.twelveHour)
        }

        SettingsRow {
            title: "Así se ve"
            value: Clock.label
        }
    }
}
