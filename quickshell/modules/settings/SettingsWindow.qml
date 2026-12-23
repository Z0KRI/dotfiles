// La ventana de Ajustes: barra lateral a la izquierda, y a la derecha la
// barra de herramientas (‹ › y el título) sobre la página de la sección.
//
// Cada página es un Component y el Loader carga solo la que se ve. Al cambiar
// de sección la anterior se destruye: por eso una página puede encender algo
// al nacer (buscar redes Wi-Fi) y apagarlo al morir, y no queda nada
// buscando en segundo plano.

import QtQuick
import Quickshell
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.core.components.templates
import qs.domain.settings
import qs.domain.desktop
import qs.domain.gdrive
import qs.domain.users
import qs.domain.network
import qs.domain.power
import qs.domain.system
import qs.domain.time
import qs.modules.settings.pages

AppWindow {
    id: root

    // El nombre de la ventana, como la app de macOS: "Ajustes del Sistema".
    // Es lo que ves en la barra y en Mission Control (ver ActiveWindow), y
    // con lo que la encuentra la regla de Hyprland que la hace flotar.
    title: "Ajustes del Sistema"

    onCloseRequested: SettingsControl.close()

    // Cerrada desde Hyprland (SUPER + Q): avisar para que el LazyLoader la
    // descargue. Si no, la próxima vez "abrir" no haría nada.
    onClosed: SettingsControl.close()

    readonly property var current: SettingsCatalog.find(SettingsControl.section)
                                   ?? SettingsCatalog.find("about")

    // El título de la barra. En Red es el nombre del servicio (como en
    // macOS, que ahí enseña "USB 10/100/1000 LAN"), no el de la sección.
    readonly property string heading: root.current.id === "network" && EthernetControl.current
        ? EthernetControl.current.name : root.current.title

    // Debajo del título, chiquito, como en Batería de macOS ("▭ Nivel de
    // batería: 55 %"). Vacío en las demás secciones.
    readonly property string subheading: root.current.id === "battery" ? BatteryHealth.statusText : ""

    readonly property var pages: ({
        wifi: wifiPage,
        bluetooth: bluetoothPage,
        network: networkPage,
        battery: batteryPage,
        iphone: phonePage,
        taildrop: taildropPage,
        users: usersPage,
        accounts: accountsPage,
        gdrive: gdrivePage,
        notifications: notificationsPage,
        sound: soundPage,
        appearance: appearancePage,
        displays: displaysPage,
        keyboard: keyboardPage,
        menubar: menuBarPage,
        island: islandPage,
        airpods: airPodsPage,
        spotlight: spotlightPage,
        general: generalPage,
        about: aboutPage,
        update: updatePage,
        storage: storagePage,
        datetime: dateTimePage,
        language: languagePage
    })

    sidebar: SettingsSidebar {
        anchors.fill: parent
    }

    toolbar: Item {
        anchors.fill: parent

        NavButtons {
            id: nav

            anchors.left: parent.left
            anchors.leftMargin: root.ui.px(14)
            anchors.verticalCenter: parent.verticalCenter

            canGoBack: SettingsControl.canGoBack
            canGoForward: SettingsControl.canGoForward
            onBack: SettingsControl.back()
            onForward: SettingsControl.forward()
        }

        Column {
            anchors.left: nav.right
            anchors.leftMargin: root.ui.px(12)
            anchors.right: parent.right
            anchors.rightMargin: root.ui.px(14)
            anchors.verticalCenter: parent.verticalCenter

            Label {
                width: parent.width
                text: root.heading
                color: Theme.window.text
                font.pixelSize: root.subheading !== "" ? root.ui.window.fontBody + 1 : root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Row {
                visible: root.subheading !== ""
                spacing: root.ui.px(5)

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Theme.batteryIcon(Battery.level, Battery.charging)
                    size: root.ui.px(13)
                    color: Theme.window.textMuted
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.subheading
                    color: Theme.window.textMuted
                    font.pixelSize: root.ui.window.fontCaption
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.pages[root.current.id] ?? aboutPage
    }

    // Las hojas modales viven en la ventana y no en las páginas: si cambias de
    // sección a media espera, siguen a la vista.
    //
    // "¿Conservar esta configuración de pantalla?": si cierras Ajustes, el
    // dominio igual revierte al llegar a 0.
    // El emparejamiento de Bluetooth: si cierras Ajustes, se cancela.
    // Las de Wi-Fi (detalles, contraseña y "¿Eliminar?"): igual, se cancelan.
    //
    // El orden importa: las de más abajo en la lista quedan ENCIMA. Por eso
    // "¿Eliminar la red?" va después de los detalles, que es desde donde se pide.
    overlay: [
        ConfirmSheet {
            anchors.fill: parent

            shown: Displays.confirming
            icon: Theme.systemIcons.monitorCheck
            tint: Theme.window.tiles.blue
            title: "¿Conservar esta configuración de pantalla?"
            message: "Si no la conservas, vuelve a la anterior en " + Displays.secondsLeft
                     + (Displays.secondsLeft === 1 ? " segundo." : " segundos.")
            rejectText: "Revertir"
            acceptText: "Conservar"
            onAccepted: Displays.keep()
            onRejected: Displays.revert()
        },

        PairingSheet {
            anchors.fill: parent
        },

        WifiDetailsSheet {
            anchors.fill: parent
        },

        WifiPasswordSheet {
            anchors.fill: parent
        },

        EthernetDetailsSheet {
            anchors.fill: parent
        },

        ConfirmSheet {
            id: deleteSheet

            anchors.fill: parent

            property string service: ""

            shown: EthernetControl.deleting !== ""
            onShownChanged: {
                if (deleteSheet.shown)
                    deleteSheet.service = EthernetControl.find(EthernetControl.deleting)?.name ?? "";
            }
            Component.onDestruction: EthernetControl.cancelDelete()

            icon: Theme.systemIcons.ethernet
            tint: Theme.window.tiles.gray
            title: "¿Eliminar el servicio «" + deleteSheet.service + "»?"
            message: "Se borra su configuración guardada (IP, DNS, proxy) y se desconecta. "
                     + "Al activarlo de nuevo, NetworkManager crea una conexión nueva con DHCP."
            rejectText: "Cancelar"
            acceptText: "Eliminar"
            destructive: true
            onAccepted: EthernetControl.confirmDelete()
            onRejected: EthernetControl.cancelDelete()
        },

        ConfirmSheet {
            id: forgetSheet

            anchors.fill: parent

            // El nombre se recuerda para que no se borre del texto mientras
            // la hoja se desvanece.
            property string network: ""

            shown: WifiControl.forgetting !== ""
            onShownChanged: {
                if (forgetSheet.shown)
                    forgetSheet.network = WifiControl.forgetting;
            }
            Component.onDestruction: WifiControl.cancelForget()

            icon: Theme.systemIcons.wifi.high
            tint: Theme.window.tiles.blue
            title: "¿Eliminar la red Wi-Fi «" + forgetSheet.network + "»?"
            message: "Este equipo ya no se conectará solo a esta red. Para volver a usarla "
                     + "tendrás que escribir su contraseña."
            rejectText: "Cancelar"
            acceptText: "Eliminar"
            destructive: true
            onAccepted: WifiControl.confirmForget()
            onRejected: WifiControl.cancelForget()
        },

        AddDriveSheet {
            anchors.fill: parent
        },

        // Usuarios y grupos. Solo hay una abierta a la vez (Users.sheet).
        UserDetailsSheet {
            anchors.fill: parent
        },

        AddUserSheet {
            anchors.fill: parent
        },

        UserPasswordSheet {
            anchors.fill: parent
        },

        DeleteUserSheet {
            anchors.fill: parent
        },

        AddGroupSheet {
            anchors.fill: parent
        },

        GroupDetailsSheet {
            anchors.fill: parent
        },

        ConfirmSheet {
            id: deleteGroupSheet

            anchors.fill: parent

            // Se recuerda para que no se borre del texto al desvanecerse.
            property string group: ""

            shown: Users.sheet === "group-delete"
            onShownChanged: {
                if (deleteGroupSheet.shown)
                    deleteGroupSheet.group = Users.selectedGroup;
            }

            icon: Theme.systemIcons.users
            tint: Theme.window.tiles.gray
            title: "¿Eliminar el grupo «" + deleteGroupSheet.group + "»?"
            message: Users.error !== "" ? Users.error
                : "Las cuentas que están en él no se borran, pero pierden lo que el grupo les permitía."
            acceptText: Users.busy ? "Esperando…" : "Eliminar grupo"
            destructive: true
            onAccepted: Users.deleteGroup()
            onRejected: Users.back()
        },

        ConfirmSheet {
            id: unlinkSheet

            anchors.fill: parent

            // Se recuerda para que no se borre del texto al desvanecerse.
            property string account: ""

            shown: GDrive.removing !== null
            onShownChanged: {
                if (unlinkSheet.shown)
                    unlinkSheet.account = GDrive.removing.name;
            }
            Component.onDestruction: GDrive.cancelRemove()

            icon: Theme.systemIcons.externalDrive
            tint: Theme.window.tiles.green
            title: "¿Desvincular «" + unlinkSheet.account + "»?"
            message: "Su carpeta y las copias descargadas se quitan de este equipo. Tus archivos "
                     + "siguen en Google Drive, y tus otros equipos no cambian."
            rejectText: "Cancelar"
            acceptText: "Desvincular"
            destructive: true
            onAccepted: GDrive.confirmRemove()
            onRejected: GDrive.cancelRemove()
        },

        // "Más información…" de Actualización de software.
        UpdateDetailsSheet {
            anchors.fill: parent
        },

        // La ⓘ de "Actualizaciones automáticas".
        UpdateAutomaticSheet {
            anchors.fill: parent
        },

        // El (i) de "Salud de la batería".
        BatteryHealthSheet {
            anchors.fill: parent
        },

        // Almacenamiento: "¿Vaciar la papelera?" y "¿Limpiar la caché?".
        ConfirmSheet {
            id: cleanSheet

            anchors.fill: parent

            // Lo que se pidió, recordado para que el texto no cambie mientras
            // la hoja se desvanece.
            property string what: ""
            property string amount: ""

            shown: Storage.confirming !== ""
            onShownChanged: {
                if (!cleanSheet.shown)
                    return;
                cleanSheet.what = Storage.confirming;
                cleanSheet.amount = Storage.format(cleanSheet.what === "trash" ? Storage.trashBytes : Storage.oldPackagesBytes);
            }
            Component.onDestruction: Storage.cancel()

            icon: cleanSheet.what === "trash" ? Theme.systemIcons.storage.trash : Theme.systemIcons.storage.packages
            tint: cleanSheet.what === "trash" ? Theme.window.tiles.brown : "#64d2ff"
            title: cleanSheet.what === "trash" ? "¿Vaciar la papelera?" : "¿Limpiar la caché de pacman?"
            message: cleanSheet.what === "trash"
                ? "Se borran para siempre los archivos de la papelera (" + cleanSheet.amount + "). No se puede deshacer."
                : "Se quitan " + cleanSheet.amount + " de paquetes descargados que ya no son los instalados "
                  + "(pacman -Sc). Los que tienes instalados se quedan, por si los reinstalas. Te pide tu contraseña."
            rejectText: "Cancelar"
            acceptText: cleanSheet.what === "trash" ? "Vaciar papelera" : "Limpiar"
            destructive: cleanSheet.what === "trash"
            onAccepted: Storage.confirm()
            onRejected: Storage.cancel()
        },

        // Fecha y hora: "Establecer…" y "Cambiar…" (zona).
        SetTimeSheet {
            anchors.fill: parent
        },

        PickerSheet {
            id: zoneSheet

            anchors.fill: parent

            shown: DateTime.pickingZone
            icon: Theme.systemIcons.globe
            tint: Theme.window.tiles.blue
            title: "Zona horaria"
            subtitle: "Busca la ciudad más cercana, su país o la zona (UTC−6, hora central…)."
            placeholder: "Ciudad, país o zona"
            loading: DateTime.zonesLoading
            current: DateTime.zone
            items: DateTime.searchZones(zoneSheet.query).map(entry => ({
                value: entry.zone, title: entry.city, detail: entry.detail, trailing: entry.offset
            }))
            onPicked: value => DateTime.pickZone(value)
            onDismissed: DateTime.closeZones()
            Component.onDestruction: DateTime.closeZones()
        },

        // Idioma y región: agregar idioma, elegir región y "¿Cerrar sesión?".
        PickerSheet {
            id: languageSheet

            anchors.fill: parent

            shown: LanguageRegion.addingLanguage
            icon: Theme.systemIcons.globe
            tint: Theme.window.tiles.blue
            title: "Agregar idioma"
            subtitle: "Se agrega al final de tus idiomas preferidos. Si uno no está instalado, se instala al ponerlo como principal (pide tu contraseña)."
            placeholder: "Idioma o país"
            items: LanguageRegion.searchLanguages(languageSheet.query)
            onPicked: value => LanguageRegion.addLanguage(value)
            onDismissed: LanguageRegion.closeAddLanguage()
            Component.onDestruction: LanguageRegion.closeAddLanguage()
        },

        PickerSheet {
            id: regionSheet

            anchors.fill: parent

            shown: LanguageRegion.pickingRegion
            icon: Theme.systemIcons.globe
            tint: Theme.window.tiles.blue
            title: "Región"
            subtitle: "Decide cómo se escriben las fechas, las horas, los números y la moneda en tus apps."
            placeholder: "País"
            current: LanguageRegion.region
            items: LanguageRegion.searchRegions(regionSheet.query)
            onPicked: value => LanguageRegion.setRegion(value)
            onDismissed: LanguageRegion.closeRegions()
            Component.onDestruction: LanguageRegion.closeRegions()
        },

        ConfirmSheet {
            anchors.fill: parent

            shown: LanguageRegion.confirmingLogout
            Component.onDestruction: LanguageRegion.cancelLogout()

            icon: Theme.systemIcons.globe
            tint: Theme.window.tiles.blue
            title: "¿Cerrar sesión ahora?"
            message: "Se cierran todas tus apps; guarda lo que tengas abierto. Al volver a entrar, "
                     + "todo usa el idioma y la región nuevos."
            rejectText: "Más tarde"
            acceptText: "Cerrar sesión"
            destructive: true
            onAccepted: LanguageRegion.logout()
            onRejected: LanguageRegion.cancelLogout()
        }
    ]

    Component { id: wifiPage; WifiPage {} }
    Component { id: bluetoothPage; BluetoothPage {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: batteryPage; BatteryPage {} }
    Component { id: phonePage; PhonePage {} }
    Component { id: taildropPage; TaildropPage {} }
    Component { id: usersPage; UsersPage {} }
    Component { id: accountsPage; AccountsPage {} }
    Component { id: gdrivePage; GDrivePage {} }
    Component { id: notificationsPage; NotificationsPage {} }
    Component { id: soundPage; SoundPage {} }
    Component { id: appearancePage; AppearancePage {} }
    Component { id: displaysPage; DisplaysPage {} }
    Component { id: keyboardPage; KeyboardPage {} }
    Component { id: menuBarPage; MenuBarPage {} }
    Component { id: islandPage; IslandPage {} }
    Component { id: airPodsPage; AirPodsPage {} }
    Component { id: spotlightPage; SpotlightPage {} }
    Component { id: generalPage; GeneralPage {} }
    Component { id: aboutPage; AboutPage {} }
    Component { id: updatePage; UpdatePage {} }
    Component { id: storagePage; StoragePage {} }
    Component { id: dateTimePage; DateTimePage {} }
    Component { id: languagePage; LanguageRegionPage {} }
}
