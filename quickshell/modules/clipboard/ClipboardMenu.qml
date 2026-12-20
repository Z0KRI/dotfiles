pragma ComponentBehavior: Bound

// (Bound: los delegados del Repeater pueden leer los id de afuera, como
// `root`, y qmllint lo sabe.)
//
// El menú del portapapeles: el del clic derecho en una fila y el del botón
// ⋯ de arriba. Los dos son la misma pieza con otras opciones.
//
// Vive DENTRO del panel, encima de todo, y se coloca donde le digan sin
// salirse del panel (el panel es una ventana de capa: lo que se salga no se
// ve). Una capa del tamaño del panel detrás del menú atrapa el clic de
// "afuera" para cerrarlo, igual que PopupButton.
//
// Las opciones son las de SearchClipboard.actionsFor: cada una con su id,
// su texto, su ícono (una clave de Theme.systemIcons.clipboard) y si cierra
// el panel; un "-" es una raya entre grupos.
//
// (Aquí arriba no puede haber llaves, ni en comentarios: el escáner de
// Quickshell da por terminada la cabecera en la primera línea con una, y
// los import de abajo ya no los vería.)

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property var options: []
    readonly property bool open: layer.visible

    // Donde se pidió. El menú se acomoda con un binding y no al abrir: su
    // alto se sabe hasta que la columna acomoda las opciones nuevas.
    property real wantedX: 0
    property real wantedY: 0

    signal triggered(var option)

    // Abre el menú con la esquina de arriba a la izquierda en (x, y), en
    // coordenadas del panel. Si no cabe, se recorre hacia adentro (como los
    // menús de macOS cerca del borde de la pantalla).
    function popup(x, y, options): void {
        root.options = options;
        root.wantedX = x;
        root.wantedY = y;
        layer.visible = true;
    }

    function close(): void {
        layer.visible = false;
    }

    Item {
        id: layer

        anchors.fill: parent
        visible: false

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.close()
            onWheel: wheel => wheel.accepted = true
        }

        Rectangle {
            id: menu

            x: Math.max(root.ui.px(6), Math.min(root.width - menu.width - root.ui.px(6), root.wantedX))
            y: Math.max(root.ui.px(6), Math.min(root.height - menu.height - root.ui.px(6), root.wantedY))
            width: root.ui.px(212)
            height: list.implicitHeight + root.ui.px(10)
            radius: root.ui.px(12)
            color: Qt.rgba(0.11, 0.11, 0.12, 0.97)
            border.width: 1
            border.color: Theme.glass.border

            // Para que un clic en el borde del menú no lo cierre.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Column {
                id: list

                x: root.ui.px(5)
                y: root.ui.px(5)
                width: parent.width - root.ui.px(10)

                Repeater {
                    model: root.options

                    Loader {
                        id: entry

                        required property var modelData

                        width: list.width
                        sourceComponent: entry.modelData === "-" ? rule : option

                        Component {
                            id: rule

                            Separator {}
                        }

                        Component {
                            id: option

                            MenuItem {
                                icon: Theme.systemIcons.clipboard[entry.modelData.icon] ?? ""
                                text: entry.modelData.text
                                contentColor: entry.modelData.id === "remove" || entry.modelData.id === "clear"
                                              ? Theme.glass.destructive : Theme.glass.content
                                onTriggered: {
                                    root.close();
                                    root.triggered(entry.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
