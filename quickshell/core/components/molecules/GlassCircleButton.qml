// MOLÉCULA: botón redondo con un ícono, sobre el negro del marco: la × de una
// tarjeta de notificación o del portapapeles, la flecha de enviar. Es el
// CircleButton de la familia "glass" (CircleButton es el de Ajustes).
//
// Lleva un MouseArea y no un TapHandler a propósito: estos botones van encima
// de tarjetas que también se pueden tocar, y el MouseArea se queda con el clic
// para que no le llegue a la tarjeta de abajo.

import QtQuick
import qs.core.theme
import qs.core.components.atoms

Rectangle {
    id: root

    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property int iconSize: Math.round(root.width * 0.46)
    property color iconColor: Theme.glass.content

    // El fondo en reposo y con el ratón encima.
    property color idleColor: Theme.glass.tile
    property color hoverColor: Theme.glass.tileHover

    signal clicked()

    implicitWidth: root.ui.px(26)
    implicitHeight: root.implicitWidth
    radius: width / 2

    color: area.containsMouse && root.enabled ? root.hoverColor : root.idleColor

    Icon {
        anchors.centerIn: parent
        icon: root.icon
        size: root.iconSize
        color: root.iconColor
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
