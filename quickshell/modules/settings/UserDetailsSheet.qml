// La ⓘ de una cuenta: quién es, su contraseña y si administra el equipo. El
// interruptor no se aplica hasta Aceptar, como en macOS.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    // Se recuerda para que no se vacíe mientras la hoja se desvanece.
    property var user: null
    property bool admin: false

    shown: Users.sheet === "user" && Users.user !== null
    cardWidth: root.ui.px(460)
    cardColor: Theme.window.background

    onShownChanged: {
        if (!root.shown)
            return;
        root.user = Users.user;
        root.admin = Users.user.admin;
    }

    function submit(): void {
        if (!Users.busy)
            Users.saveUser(root.admin);
    }

    onReturnPressed: root.submit()
    onEscapePressed: Users.back()

    Avatar {
        anchors.horizontalCenter: parent.horizontalCenter
        size: root.ui.px(56)
        name: root.user?.title ?? ""
        source: root.user?.picture ? "file://" + root.user.picture : ""
    }

    SettingsGroup {
        SettingsRow {
            visible: (root.user?.fullName ?? "") !== ""
            title: "Nombre completo"
            value: root.user?.fullName ?? ""
        }

        SettingsRow {
            title: "Nombre de la cuenta"
            value: root.user?.name ?? ""
        }

        SettingsRow {
            title: "Contraseña"

            PushButton {
                enabled: !Users.busy
                text: root.user?.me ? "Cambiar…" : "Restablecer…"
                onClicked: Users.open("password")
            }
        }
    }

    SettingsGroup {
        ToggleRow {
            title: "Permitir a esta persona administrar este equipo"
            subtitle: Users.adminLock
            enabled: Users.adminLock === "" && !Users.busy
            checked: root.admin
            onToggled: root.admin = !root.admin
        }
    }

    UserSheetFooter {
        extraText: root.user?.me ? "" : "Eliminar usuario…"
        extraEnabled: Users.deleteLock === ""
        onExtra: Users.open("delete")
        onAccepted: root.submit()
    }
}
