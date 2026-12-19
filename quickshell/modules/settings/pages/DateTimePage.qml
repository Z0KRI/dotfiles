// Ajustes › General › Fecha y hora, como en macOS:
//   - Ajustar fecha y hora automáticamente (NTP), de qué servidor, y la
//     fecha y hora de ahora con "Establecer…" (solo sin lo automático);
//   - la zona horaria: automática por ubicación, o eligiendo la ciudad más
//     cercana ("Cambiar…" abre la hoja con el buscador);
//   - Hora de 24 horas.
//
// Las hojas (elegir zona, poner la hora) las pone la ventana de Ajustes.
// La página solo pinta: las reglas son de DateTime.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.time

SettingsPage {
    id: root

    Component.onCompleted: DateTime.refresh()

    // "sábado, 19 de diciembre de 2026, 10:30 p.m."
    readonly property string now: {
        const time = DateTime.twelveHour ? "h:mm ap" : "HH:mm";
        return Clock.now.toLocaleString(Clock.locale, "dddd, d 'de' MMMM 'de' yyyy, " + time);
    }

    // ── La hora ──────────────────────────────────────────────
    SettingsGroup {
        footer: DateTime.lastError

        ToggleRow {
            title: "Ajustar fecha y hora automáticamente"
            subtitle: DateTime.canAutomatic ? "" : "Este equipo no tiene un servicio de hora por red (systemd-timesyncd)."
            enabled: DateTime.canAutomatic && !DateTime.applying
            checked: DateTime.automatic
            onToggled: DateTime.setAutomatic(!DateTime.automatic)
        }

        SettingsRow {
            visible: DateTime.automatic
            title: "Fuente"
            subtitle: DateTime.synced ? "Hora sincronizada" : "Esperando la primera sincronización…"
            dot: DateTime.synced ? Theme.colors.success : Theme.colors.warning
            value: DateTime.server !== "" ? DateTime.server : "systemd-timesyncd"
        }

        SettingsRow {
            title: "Fecha y hora"
            subtitle: Clock.capitalize(root.now)

            PushButton {
                enabled: !DateTime.automatic && !DateTime.applying
                text: "Establecer…"
                onClicked: DateTime.openSetTime()
            }
        }
    }

    // ── La zona ──────────────────────────────────────────────
    SettingsGroup {
        ToggleRow {
            title: "Establecer la zona horaria automáticamente usando tu ubicación actual"
            subtitle: "Tu ubicación aproximada sale de tu conexión a internet; se revisa cada 2 horas."
            checked: DateTime.autoZone
            onToggled: DateTime.setAutoZone(!DateTime.autoZone)
        }

        SettingsRow {
            title: "Zona horaria"
            subtitle: DateTime.offsetLabel
            value: DateTime.zoneLabel

            PushButton {
                enabled: !DateTime.autoZone && !DateTime.applying
                text: "Cambiar…"
                onClicked: DateTime.openZones()
            }
        }

        SettingsRow {
            title: "Ciudad más cercana"
            value: DateTime.city
        }

        SettingsRow {
            visible: DateTime.needsRestart
            icon: Theme.systemIcons.warning
            tint: Theme.window.tiles.orange
            title: "La barra sigue con la zona anterior"
            subtitle: "Los programas leen la zona al arrancar. Reinicia la shell para que la barra la use; "
                      + "las demás apps, al volver a abrirlas."

            PushButton {
                text: "Reiniciar shell"
                onClicked: DateTime.restartShell()
            }
        }
    }

    // ── El formato ───────────────────────────────────────────
    SettingsGroup {
        footer: "También se cambia en Barra de menús."

        ToggleRow {
            title: "Hora de 24 horas"
            subtitle: "Ahora: " + Clock.now.toLocaleString(Clock.locale, DateTime.twelveHour ? "h:mm ap" : "HH:mm")
            checked: !DateTime.twelveHour
            onToggled: DateTime.setTwelveHour(!DateTime.twelveHour)
        }
    }
}
