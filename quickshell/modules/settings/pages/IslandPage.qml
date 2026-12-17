// Ajustes › Isla dinámica: qué sale en la isla y cómo se abre.
// Las notificaciones tienen su propia sección (tienen más reglas: No
// molestar, llamadas, apps); aquí solo se enlaza a ella.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.island
import qs.domain.notifications
import qs.domain.power
import qs.domain.settings

SettingsPage {
    id: root

    SettingsHero {
        icon: Theme.systemIcons.island
        tint: Theme.window.tiles.black
        title: "Isla dinámica"
        description: "La píldora del borde de arriba: el volumen y el brillo al cambiarlos, "
                     + "tus AirPods, tu teclado y tu iPhone, la batería, lo que suena y lo que te llega."
    }

    SettingsGroup {
        header: "Mostrar en la isla"

        ToggleRow {
            glyph: Theme.systemIcons.volume.high
            title: "Volumen"
            subtitle: "Al subir o bajar el volumen, por unos segundos."
            checked: IslandOccupants.volume
            onToggled: IslandOccupants.setVolume(!IslandOccupants.volume)
        }

        ToggleRow {
            glyph: Theme.systemIcons.sun
            title: "Brillo"
            subtitle: "Al usar las teclas de brillo (en el teclado Apple, F1 y F2)."
            checked: IslandOccupants.brightness
            onToggled: IslandOccupants.setBrightness(!IslandOccupants.brightness)
        }

        ToggleRow {
            glyph: Theme.systemIcons.batteryLevel.full
            title: "Batería"
            subtitle: "Al conectar el cargador, y cuando baja del 20 %, del 10 % y del 5 %."
            checked: IslandOccupants.battery
            onToggled: IslandOccupants.setBattery(!IslandOccupants.battery)

            // En una computadora de escritorio la fila no tiene sentido.
            visible: Battery.present
        }

        ToggleRow {
            glyph: Theme.systemIcons.music
            title: "Música"
            subtitle: "Lo que suena, con su carátula. Se queda mientras haya pista."
            checked: IslandOccupants.player
            onToggled: IslandOccupants.setPlayer(!IslandOccupants.player)
        }

        ToggleRow {
            glyph: Theme.systemIcons.device.headphones
            title: "AirPods"
            subtitle: "Al conectarlas, con su batería, y al cambiar el control de ruido."
            checked: IslandOccupants.airpods
            onToggled: IslandOccupants.setAirPods(!IslandOccupants.airpods)
        }

        ToggleRow {
            glyph: Theme.systemIcons.device.keyboard
            title: "Teclado"
            subtitle: "Al conectar un teclado Bluetooth, con su batería, y cuando le queda poca."
            checked: IslandOccupants.keyboard
            onToggled: IslandOccupants.setKeyboard(!IslandOccupants.keyboard)
        }

        ToggleRow {
            glyph: Theme.systemIcons.device.phone
            title: "iPhone"
            subtitle: "Al conectarse tu iPhone, con su batería."
            checked: IslandOccupants.phone
            onToggled: IslandOccupants.setPhone(!IslandOccupants.phone)
        }

        SettingsRow {
            glyph: Theme.systemIcons.bell
            title: "Notificaciones"
            value: NotificationSettings.banners ? "Activadas" : "Desactivadas"
            navigates: true
            onActivated: SettingsControl.go("notifications")
        }
    }

    SettingsGroup {
        header: "Comportamiento"

        ToggleRow {
            title: "Abrir al pasar el mouse"
            subtitle: "Despliega la tarjeta tras un momento encima. Apagado, se abre con un clic."
            checked: IslandOccupants.expandOnHover
            onToggled: IslandOccupants.setExpandOnHover(!IslandOccupants.expandOnHover)
        }
    }
}