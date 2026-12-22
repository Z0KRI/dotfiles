// Ajustes › Taildrop: tu AirDrop con Tailscale. Recibir sí o no, adónde
// llega lo que te mandas, cómo está Tailscale y quiénes son tus dispositivos.
//
// Dos piezas distintas, como en Ajustes › iPhone:
//   taildrop.service   el que RECIBE (de usuario; lo enciende el interruptor)
//   tailscaled         el demonio de Tailscale (del sistema): sin él no hay
//                      nada que recibir ni a quién mandar
//
// Todo se lee de domain/taildrop/Taildrop.qml.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.taildrop

SettingsPage {
    id: root

    // Mientras la página está abierta, se pregunta cada 5 s: el mismo
    // contador que el Centro de control.
    Component.onCompleted: Taildrop.watch()
    Component.onDestruction: Taildrop.unwatch()

    readonly property var icons: Theme.systemIcons.taildrop

    SettingsHero {
        icon: root.icons.icon
        tint: Theme.window.tiles.blue
        title: "Taildrop"
        description: "Manda archivos y carpetas entre tus dispositivos de Tailscale, como "
                     + "AirDrop: arrástralos a la isla o usa clic derecho › Enviar con Tailscale "
                     + "en Nautilus. Lo que te manden llega a " + Taildrop.downloadName + "."
        showSwitch: Taildrop.installed
        checked: Taildrop.receiving
        onToggled: Taildrop.toggleReceiving()
    }

    // Sin Tailscale no hay más que decir.
    SettingsGroup {
        visible: !Taildrop.installed && Taildrop.checked
        footer: "Instálalo con ./install.sh --taildrop desde tus dotfiles: trae Tailscale, "
                + "el servicio que recibe y la opción de Nautilus."

        SettingsRow {
            glyph: Theme.systemIcons.warning
            title: "Tailscale no está instalado"
        }
    }

    SettingsGroup {
        visible: Taildrop.installed
        footer: Taildrop.receiveProblem

        SettingsRow {
            glyph: root.icons.received
            title: "Recibir archivos"
            subtitle: Taildrop.receiving
                ? "Lo que te mandes desde tus otros dispositivos llega solo."
                : "Lo que te manden espera en Tailscale hasta que lo actives."
            value: Taildrop.receiving ? "Activado" : "Desactivado"
        }

        SettingsRow {
            glyph: root.icons.folder
            title: "Carpeta"
            subtitle: Taildrop.downloadDir
                      + "\nLas carpetas viajan como .zip y aquí se descomprimen solas."

            PushButton {
                text: "Abrir"
                onClicked: Taildrop.openDownloads()
            }
        }

        SettingsRow {
            glyph: Theme.systemIcons.globe
            title: "Tailscale"
            subtitle: Taildrop.daemonVersion !== "" ? "tailscaled " + Taildrop.daemonVersion : ""
            value: Taildrop.problem !== "" ? Taildrop.problem : "Conectado"
        }

        SettingsRow {
            visible: Taildrop.selfName !== ""
            glyph: Theme.systemIcons.laptop
            title: "Este equipo"
            value: Taildrop.selfName
        }
    }

    // Tus dispositivos: los que pueden recibir lo que mandes. Taildrop solo
    // manda entre aparatos de la misma cuenta, así que aquí no salen los de
    // otras personas aunque estén en tu tailnet.
    SettingsGroup {
        visible: Taildrop.installed && Taildrop.connected
        header: "Tus dispositivos"
        footer: Taildrop.devices.length === 0
            ? (Taildrop.devicesLoaded ? "No hay otros dispositivos tuyos en Tailscale." : "Buscando…")
            : Taildrop.onlineCount + " de " + Taildrop.devices.length + " en línea. "
              + "En el iPhone, mandas desde Compartir › Tailscale."

        Repeater {
            model: Taildrop.devices

            SettingsRow {
                required property var modelData

                glyph: root.icons.device[modelData.kind] ?? root.icons.device.desktop
                title: modelData.name
                subtitle: modelData.state
                value: modelData.system
                // El punto va antes del subtítulo: "● En línea".
                dot: modelData.online ? "#30d158" : "transparent"
            }
        }
    }
}
