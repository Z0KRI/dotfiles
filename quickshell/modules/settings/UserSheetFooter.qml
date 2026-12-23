// El pie de las hojas de Usuarios y grupos: el error (o el aviso) y los
// botones. A la izquierda, si hace falta, uno para eliminar.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.users

Column {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // Lo que está mal en lo escrito. Manda sobre el error del último intento.
    property string problem: ""
    property string acceptText: "Aceptar"
    property bool ready: true
    property bool destructive: false
    property string extraText: ""
    property bool extraEnabled: true

    signal accepted()
    signal extra()

    width: parent ? parent.width : implicitWidth
    spacing: root.ui.px(14)

    Label {
        readonly property string wrong: root.problem !== "" ? root.problem : Users.error

        visible: text !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: wrong !== "" ? wrong : Users.notice
        color: wrong !== "" ? Theme.window.destructive : Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption + 1
    }

    Item {
        width: parent.width
        height: buttons.height

        PushButton {
            visible: root.extraText !== ""
            enabled: root.extraEnabled && !Users.busy
            text: root.extraText
            onClicked: root.extra()
        }

        Row {
            id: buttons

            anchors.right: parent.right
            spacing: root.ui.px(10)

            PushButton {
                width: root.ui.px(96)
                enabled: !Users.busy
                text: "Cancelar"
                onClicked: Users.back()
            }

            PushButton {
                width: root.ui.px(130)
                primary: !root.destructive
                destructive: root.destructive
                enabled: root.ready && !Users.busy
                text: Users.busy ? "Esperando…" : root.acceptText
                onClicked: root.accepted()
            }
        }
    }
}
