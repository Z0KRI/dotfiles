// Ajustes › Notificaciones: No molestar, los avisos en la isla, qué apps
// pueden notificarte y el historial.
//
// La lista de apps se llena sola: cada app aparece la primera vez que te
// manda algo, como en macOS. Apagar una no la borra de la lista; "olvidar"
// sí (y vuelve a aparecer si te escribe otra vez).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.notifications

SettingsPage {
    id: root

    SettingsHero {
        icon: Theme.systemIcons.bell
        tint: Theme.window.tiles.red
        title: "Notificaciones"
        description: "Tu shell es el servidor de notificaciones: todo lo que llega, "
                     + "de la computadora o del iPhone, pasa por aquí."
    }

    SettingsGroup {
        ToggleRow {
            icon: Theme.systemIcons.moon
            tint: Theme.window.tiles.indigo
            title: "No molestar"
            subtitle: "No salen en la isla, pero se guardan en el historial."
            checked: DoNotDisturb.active
            onToggled: DoNotDisturb.toggle()
        }

        ToggleRow {
            glyph: Theme.systemIcons.phoneCall
            title: "Permitir llamadas"
            subtitle: "Las llamadas del iPhone suenan aunque esté activo No molestar."
            checked: NotificationSettings.allowCalls
            onToggled: NotificationSettings.setAllowCalls(!NotificationSettings.allowCalls)
        }
    }

    SettingsGroup {
        footer: "Apagado, las notificaciones solo se guardan; las llamadas siguen sonando."

        ToggleRow {
            glyph: Theme.systemIcons.island
            title: "Mostrar avisos en la isla"
            checked: NotificationSettings.banners
            onToggled: NotificationSettings.setBanners(!NotificationSettings.banners)
        }
    }

    SettingsGroup {
        footer: "Si el mismo mensaje llega por la computadora y por el iPhone, solo "
                + "se queda el de la computadora."

        ToggleRow {
            glyph: Theme.systemIcons.mirror
            title: "Omitir repetidas del iPhone"
            checked: Duplicates.enabled
            onToggled: Duplicates.setEnabled(!Duplicates.enabled)
        }
    }

    SettingsGroup {
        header: "Apps"
        footer: "Salen las apps de tus dotfiles, iguales en todas tus computadoras, y las "
                + "que te notifican aquí por primera vez. Apagada, lo que mande no sale ni "
                + "se guarda; eso se decide en cada computadora."

        Repeater {
            model: NotificationSettings.apps

            ToggleRow {
                id: app

                required property var modelData

                // La tabla de glifos vive en el tema (AppGlyphs), no en las reglas.
                icon: AppGlyphs.forApp(app.modelData.name)
                iconFamily: AppGlyphs.familyForApp(app.modelData.name)
                // El icono real de la app si lo tenemos; si no, el glifo de arriba.
                image: AppGlyphs.iconSource(app.modelData.name)
                // El color de su marca; una app que no está en la tabla se
                // queda verde (iPhone) o gris (computadora).
                readonly property string brand: AppGlyphs.tintForApp(app.modelData.name)

                tint: app.brand !== "" ? app.brand : app.modelData.phone ? Theme.window.tiles.green : Theme.window.tiles.gray
                iconColor: AppGlyphs.inkForApp(app.modelData.name)
                title: app.modelData.name
                subtitle: app.modelData.phone ? "Desde el iPhone" : ""
                checked: app.modelData.allowed !== false
                onToggled: NotificationSettings.setAllowed(app.modelData.name, !app.checked)

                // Las de los dotfiles no se quitan desde aquí.
                Icon {
                    visible: !app.modelData.shared
                    icon: Theme.systemIcons.trash
                    size: root.ui.px(13)
                    color: forgetHover.hovered ? Theme.colors.error : Theme.window.textMuted

                    HoverHandler {
                        id: forgetHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: NotificationSettings.forget(app.modelData.name)
                    }
                }
            }
        }

        SettingsRow {
            visible: NotificationSettings.apps.length === 0
            title: "Todavía ninguna app te ha notificado."
        }

        // Lo que esta computadora conoce y las demás todavía no.
        SettingsRow {
            visible: NotificationSettings.pending.length > 0
            glyph: Theme.systemIcons.mirror
            title: NotificationSettings.pending.length === 1
                ? "1 app solo está en esta computadora"
                : NotificationSettings.pending.length + " apps solo están en esta computadora"
            subtitle: "Guárdalas y sube el cambio para tenerlas en las demás."

            PushButton {
                text: "Guardar en dotfiles"
                onClicked: NotificationSettings.share()
            }
        }
    }

    SettingsGroup {
        header: "Historial"

        SettingsRow {
            glyph: Theme.systemIcons.history
            title: "Guardadas"
            value: Notifications.count === 1 ? "1 notificación" : Notifications.count + " notificaciones"

            PushButton {
                text: "Borrar todas"
                destructive: true
                enabled: Notifications.count > 0
                onClicked: Notifications.dismissAll()
            }
        }
    }
}
