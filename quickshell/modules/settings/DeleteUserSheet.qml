// "¿Seguro que quieres eliminar la cuenta?": y qué hacer con su carpeta. Sale
// marcada la opción que la guarda.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    // Se recuerda para que no se borre del texto al desvanecerse.
    property string name: ""
    property string home: "archive"

    shown: Users.sheet === "delete" && Users.user !== null
    cardWidth: root.ui.px(460)
    cardColor: Theme.window.background

    onShownChanged: {
        if (!root.shown)
            return;
        root.name = Users.user.title;
        root.home = "archive";
    }

    // Enter no elimina: esto se confirma con un clic.
    onEscapePressed: Users.back()

    Column {
        width: parent.width
        spacing: root.ui.px(4)

        Label {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "¿Seguro que quieres eliminar la cuenta de «" + root.name + "»?"
            color: Theme.window.text
            font.pixelSize: root.ui.window.fontBody + 1
            font.weight: Font.Bold
        }

        Label {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "La cuenta se elimina definitivamente. Elige qué hacer con su carpeta de inicio."
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption + 1
        }
    }

    SettingsGroup {
        RadioRow {
            enabled: !Users.busy
            title: "Guardar la carpeta de inicio en un archivo"
            subtitle: "Queda comprimida en /home/Usuarios eliminados. Puede tardar si es grande."
            checked: root.home === "archive"
            onChosen: root.home = "archive"
        }

        RadioRow {
            enabled: !Users.busy
            title: "No cambiar la carpeta de inicio"
            subtitle: "Se queda en /home, tal como está."
            checked: root.home === "keep"
            onChosen: root.home = "keep"
        }

        RadioRow {
            enabled: !Users.busy
            title: "Eliminar la carpeta de inicio"
            subtitle: "Se borran todos sus archivos. No se puede deshacer."
            checked: root.home === "delete"
            onChosen: root.home = "delete"
        }
    }

    UserSheetFooter {
        destructive: true
        acceptText: "Eliminar usuario"
        onAccepted: Users.deleteUser(root.home)
    }
}
