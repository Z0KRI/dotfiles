// MOLÉCULA: una opción de menú. Ícono, texto y, a la derecha,
// un atajo o una insignia (ej. "3 actualizaciones").

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms

Surface {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property string text: ""
    property string shortcut: ""
    property string badge: ""

    // Texto e ícono. El del tema por defecto; los menús del marco lo ponen
    // en blanco, porque van sobre negro.
    property color contentColor: Theme.colors.baseContent

    signal triggered()

    // En una lista vertical, ocupa todo el ancho por defecto.
    width: parent ? parent.width : implicitWidth
    implicitHeight: root.ui.px(26)
    implicitWidth: layout.implicitWidth + root.ui.spacing.sm * 2
    radius: root.ui.px(6)

    color: root.enabled && hover.hovered
           ? Theme.colors.accent
           : Qt.alpha(Theme.colors.accent, 0)

    // Deshabilitada: se ve apagada y no reacciona.
    opacity: root.enabled ? 1 : 0.45

    RowLayout {
        id: layout

        anchors.fill: parent
        anchors.leftMargin: root.ui.spacing.sm
        anchors.rightMargin: root.ui.spacing.sm
        spacing: root.ui.spacing.sm

        // Columna fija para el ícono: los textos quedan alineados
        // aunque alguna opción no tenga ícono.
        Item {
            Layout.preferredWidth: root.ui.px(16)
            Layout.preferredHeight: root.ui.px(16)

            Icon {
                anchors.centerIn: parent
                icon: root.icon
                size: root.ui.px(14)
                color: root.contentColor
                visible: root.icon !== ""
            }
        }

        Label {
            Layout.fillWidth: true
            text: root.text
            color: root.contentColor
            elide: Text.ElideRight
        }

        // Insignia en forma de cápsula.
        Surface {
            visible: root.badge !== ""
            implicitHeight: root.ui.px(18)
            implicitWidth: badgeLabel.implicitWidth + root.ui.px(12)
            radius: height / 2
            color: Theme.glass.hover

            Label {
                id: badgeLabel
                anchors.centerIn: parent
                text: root.badge
                color: root.contentColor
                font.pixelSize: root.ui.text(11)
            }
        }

        Label {
            visible: root.shortcut !== ""
            text: root.shortcut
            color: root.contentColor
            opacity: 0.6
        }
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.triggered()
    }
}