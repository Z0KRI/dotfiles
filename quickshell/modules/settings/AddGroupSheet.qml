// La hoja de "Añadir grupo…". Quién está en él se elige después, en su ⓘ.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    property string name: ""

    readonly property bool ready: root.name !== "" && Users.nameProblem(root.name) === ""

    shown: Users.sheet === "group-add"
    cardWidth: root.ui.px(420)
    cardColor: Theme.window.background

    onShownChanged: {
        if (!root.shown)
            return;
        root.name = "";
        field.focusField();
    }

    function submit(): void {
        if (root.ready)
            Users.createGroup(root.name);
    }

    onReturnPressed: root.submit()
    onEscapePressed: Users.back()

    SettingsGroup {
        FieldRow {
            id: field

            title: "Nombre del grupo"
            placeholder: "familia, trabajo…"
            editable: !Users.busy
            text: root.name
            onEdited: text => root.name = text
            onAccepted: root.submit()
            onEscaped: Users.back()
        }
    }

    UserSheetFooter {
        problem: Users.nameProblem(root.name)
        ready: root.ready
        acceptText: "Crear grupo"
        onAccepted: root.submit()
    }
}
