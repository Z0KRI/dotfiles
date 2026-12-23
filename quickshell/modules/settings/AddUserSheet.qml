// La hoja de "Añadir usuario…". El nombre de la cuenta se propone solo a partir
// del nombre completo, hasta que lo escribes tú.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    property bool admin: false
    property string fullName: ""
    property string account: ""
    property bool ownAccount: false
    property string password: ""
    property string again: ""

    readonly property string problem: Users.nameProblem(root.account) || Users.passwordProblem(root.password, root.again)
    readonly property bool ready: root.account !== "" && Users.nameProblem(root.account) === ""
                                  && Users.passwordReady(root.password, root.again)

    shown: Users.sheet === "add"
    cardWidth: root.ui.px(460)
    cardColor: Theme.window.background

    // Al cerrarse no se queda la contraseña en el campo.
    onShownChanged: {
        root.password = "";
        root.again = "";
        if (!root.shown)
            return;
        root.admin = false;
        root.fullName = "";
        root.account = "";
        root.ownAccount = false;
        nameField.focusField();
    }

    function submit(): void {
        if (root.ready)
            Users.create(root.fullName, root.account, root.password, root.admin);
    }

    onReturnPressed: root.submit()
    onEscapePressed: Users.back()

    SettingsGroup {
        SettingsRow {
            title: "Usuario nuevo"

            PopupButton {
                options: [{ value: false, label: "Estándar" }, { value: true, label: "Administrador" }]
                current: root.admin
                onSelected: value => root.admin = value
            }
        }

        FieldRow {
            id: nameField

            title: "Nombre completo"
            placeholder: "Nombre completo"
            editable: !Users.busy
            text: root.fullName
            onEdited: text => {
                root.fullName = text;
                if (!root.ownAccount)
                    root.account = Users.suggest(text);
            }
            onAccepted: root.submit()
            onEscaped: Users.back()
        }

        FieldRow {
            title: "Nombre de la cuenta"
            subtitle: "Será el nombre de su carpeta de inicio."
            placeholder: "Nombre de la cuenta"
            editable: !Users.busy
            text: root.account
            onEdited: text => {
                root.account = text;
                root.ownAccount = text !== "";
            }
            onAccepted: root.submit()
            onEscaped: Users.back()
        }

        FieldRow {
            title: "Contraseña"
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
        problem: root.problem
        ready: root.ready
        acceptText: "Crear usuario"
        onAccepted: root.submit()
    }
}
