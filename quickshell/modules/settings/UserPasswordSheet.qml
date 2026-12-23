// Cambiar una contraseña. La tuya pide la que tienes ahora; la de otra cuenta
// se restablece con permiso de administrador.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    // Se recuerdan para que el texto no cambie mientras la hoja se desvanece.
    property bool mine: false
    property string name: ""

    property string current: ""
    property string password: ""
    property string again: ""

    readonly property bool ready: (!root.mine || root.current !== "")
                                  && Users.passwordReady(root.password, root.again)

    shown: Users.sheet === "password" && Users.user !== null
    cardWidth: root.ui.px(440)
    cardColor: Theme.window.background

    // Al cerrarse no se queda nada en los campos.
    onShownChanged: {
        root.current = "";
        root.password = "";
        root.again = "";
        if (!root.shown)
            return;
        root.mine = Users.user.me;
        root.name = Users.user.title;
        (root.mine ? currentField : newField).focusField();
    }

    function submit(): void {
        if (root.ready)
            Users.changePassword(root.current, root.password);
    }

    onReturnPressed: root.submit()
    onEscapePressed: Users.back()

    Label {
        width: parent.width
        text: root.mine ? "Cambiar tu contraseña" : "Restablecer la contraseña de " + root.name
        color: Theme.window.text
        font.pixelSize: root.ui.window.fontTitle
        font.weight: Font.Bold
    }

    Label {
        visible: !root.mine
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Su llavero, si tiene, seguirá con la contraseña anterior: al entrar se la pedirá."
        color: Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption + 1
    }

    SettingsGroup {
        FieldRow {
            id: currentField

            visible: root.mine
            title: "Contraseña actual"
            placeholder: "Obligatoria"
            secret: true
            editable: !Users.busy
            text: root.current
            onEdited: text => root.current = text
            onAccepted: root.submit()
            onEscaped: Users.back()
        }

        FieldRow {
            id: newField

            title: "Contraseña nueva"
            subtitle: Users.minPassword + " caracteres o más."
            placeholder: "Obligatoria"
            secret: true
            editable: !Users.busy
            text: root.password
            onEdited: text => root.password = text
            onAccepted: root.submit()
            onEscaped: Users.back()
        }

        FieldRow {
            title: "Verificar"
            placeholder: "Verificar"
            secret: true
            editable: !Users.busy
            text: root.again
            onEdited: text => root.again = text
            onAccepted: root.submit()
            onEscaped: Users.back()
        }
    }

    UserSheetFooter {
        problem: Users.passwordProblem(root.password, root.again)
        ready: root.ready
        acceptText: "Cambiar"
        onAccepted: root.submit()
    }
}
