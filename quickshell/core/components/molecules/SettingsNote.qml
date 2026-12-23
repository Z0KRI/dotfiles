// MOLÉCULA: un párrafo gris dentro de una tarjeta de Ajustes, con enlaces
// (ver LinkText). La línea de arriba sale solo si no es lo primero de la
// tarjeta, igual que en SettingsRow.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string text: ""

    signal linkActivated(string link)

    width: parent ? parent.width : implicitWidth
    implicitWidth: root.ui.px(400)
    implicitHeight: words.implicitHeight + root.ui.px(24)

    Rectangle {
        visible: root.y > 0
        x: root.ui.px(12)
        width: root.width - root.ui.px(24)
        height: 1
        color: Theme.window.separator
    }

    LinkText {
        id: words

        x: root.ui.px(12)
        y: root.ui.px(12)
        width: root.width - root.ui.px(24)
        text: root.text
        onLinkActivated: link => root.linkActivated(link)
    }
}
