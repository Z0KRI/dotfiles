// MOLÉCULA: el buscador de la barra lateral de Ajustes. Más chico que el de
// Spotlight: lupa, texto y, si escribiste algo, una ⓧ para borrarlo.
//   - Escape borra; si ya está vacío, suelta el foco.
//   - Enter avisa con accepted() (Ajustes abre el primer resultado).

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property alias text: input.text
    property string placeholder: "Buscar"

    signal accepted()

    function focusInput(): void {
        input.forceActiveFocus();
    }

    implicitWidth: root.ui.px(200)
    implicitHeight: root.ui.px(28)
    radius: height / 2
    color: Theme.window.control

    // Anillo de foco en color de acento, como en macOS.
    border.width: input.activeFocus ? 2 : 0
    border.color: Qt.alpha(Theme.colors.accent, 0.55)

    Icon {
        id: lens

        anchors.left: parent.left
        anchors.leftMargin: root.ui.px(9)
        anchors.verticalCenter: parent.verticalCenter
        icon: Theme.systemIcons.search
        size: root.ui.px(13)
        color: Theme.window.textMuted
    }

    TextInput {
        id: input

        anchors.left: lens.right
        anchors.leftMargin: root.ui.px(6)
        anchors.right: clear.visible ? clear.left : parent.right
        anchors.rightMargin: root.ui.px(6)
        anchors.verticalCenter: parent.verticalCenter

        color: Theme.window.text
        selectionColor: Theme.colors.accent
        selectedTextColor: "white"
        font.family: Theme.font.ui
        font.pixelSize: root.ui.window.fontBody
        clip: true
        selectByMouse: true
        // Sin autocorrección, como TextField.
        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData

        onAccepted: root.accepted()

        Keys.onEscapePressed: {
            if (input.text !== "")
                input.text = "";
            else
                input.focus = false;
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: root.placeholder
            color: Theme.window.textMuted
            font: input.font
        }
    }

    Icon {
        id: clear

        anchors.right: parent.right
        anchors.rightMargin: root.ui.px(8)
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text !== ""
        icon: Theme.systemIcons.clearField
        size: root.ui.px(13)
        color: Theme.window.textMuted

        TapHandler {
            onTapped: {
                input.text = "";
                input.forceActiveFocus();
            }
        }
    }
}
