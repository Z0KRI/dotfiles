pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe.)

// La ⓘ de un grupo: un interruptor por cuenta para decir quién está en él. No
// se aplica hasta Aceptar. Quien entre o salga lo nota al volver a iniciar
// sesión: Linux reparte los grupos en ese momento.

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.users

Sheet {
    id: root

    // Se recuerda para que no se vacíe mientras la hoja se desvanece.
    property string name: ""
    property var members: []

    shown: Users.sheet === "group" && Users.group !== null
    cardWidth: root.ui.px(420)
    cardColor: Theme.window.background

    onShownChanged: {
        if (!root.shown)
            return;
        root.name = Users.group.name;
        root.members = Users.group.members;
    }

    function submit(): void {
        if (!Users.busy)
            Users.saveGroup(root.members);
    }

    onReturnPressed: root.submit()
    onEscapePressed: Users.back()

    SettingsGroup {
        header: "Grupo «" + root.name + "»"
        footer: "Los cambios se notan cuando cada persona vuelva a iniciar sesión."

        Repeater {
            model: Users.users

            ToggleRow {
                id: person

                required property var modelData

                enabled: !Users.busy
                title: person.modelData.title
                checked: root.members.indexOf(person.modelData.name) >= 0
                onToggled: root.members = person.checked
                    ? root.members.filter(name => name !== person.modelData.name)
                    : root.members.concat([person.modelData.name])
            }
        }
    }

    UserSheetFooter {
        extraText: "Eliminar grupo…"
        onExtra: Users.open("group-delete")
        onAccepted: root.submit()
    }
}
