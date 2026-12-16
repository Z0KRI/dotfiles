// Lo que va dentro del cajón de la chuleta: la lista de todos tus atajos,
// agrupada por las secciones que escribiste en tu configuración, y un campo
// para filtrarla.
//
// Sale del borde de abajo, así que se lee igual que Spotlight: el campo
// abajo, pegado al marco, y la lista encima. Pero la lista NO va al revés
// como la de Spotlight. Ahí el orden importa porque hay un resultado mejor
// que los otros y tiene que quedar junto a lo que escribes; aquí no hay
// ganador, hay un catálogo, y un catálogo se lee de arriba abajo.
//
// Dos columnas, como la chuleta de cualquier programa: las teclas a la
// izquierda, alineadas entre ellas, y lo que hacen a la derecha. La columna
// de teclas tiene ancho fijo a propósito — si cada fila midiera lo suyo, las
// descripciones saldrían en diagonal y no se podría barrer la lista con la
// vista.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.shortcuts

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    signal dismissed()

    readonly property int inset: root.ui.frame.inset
    readonly property int gap: root.ui.px(10)

    // El mismo campo que Spotlight y el portapapeles: 34 de alto, en cápsula.
    readonly property int fieldHeight: root.ui.px(34)

    // El ancho de la columna de las teclas. "SUPER SHIFT ←" es la fila más
    // ancha que produce tu configuración.
    readonly property int keysWidth: root.ui.px(190)

    readonly property var entries: Keybinds.entries

    implicitWidth: root.ui.frame.shortcutsWidth
    implicitHeight: root.inset + list.height + root.gap + root.fieldHeight + root.inset

    Column {
        x: root.inset
        y: root.inset
        width: parent.width - root.inset * 2
        spacing: root.gap

        // ── La lista ──
        ScrollList {
            id: list

            width: parent.width
            maxHeight: root.ui.frame.shortcutsMaxList
            spacing: root.ui.px(1)

            // Nada que enseñar: por qué, en vez de un hueco mudo.
            Item {
                width: parent.width
                height: root.ui.px(120)
                visible: root.entries.length === 0

                Label {
                    anchors.centerIn: parent

                    text: {
                        if (!Keybinds.ready)
                            return "Leyendo tus atajos…";
                        if (Keybinds.error !== "")
                            return Keybinds.error;
                        return "Ningún atajo con «" + Keybinds.query + "»";
                    }
                    color: Theme.glass.contentMuted
                    font.pixelSize: root.ui.text(13)
                }
            }

            Repeater {
                model: root.entries

                delegate: Loader {
                    required property var modelData

                    width: list.width

                    // Un Loader no mide lo que mide su contenido salvo que
                    // ese contenido declare un alto IMPLÍCITO. Sin esta
                    // línea, dentro de un Column todas las filas medirían 0
                    // y la lista saldría como una raya.
                    height: item ? item.implicitHeight : 0

                    sourceComponent: modelData.kind === "header" ? header : row

                    // ── El título de una sección ──
                    Component {
                        id: header

                        Item {
                            width: list.width
                            implicitHeight: root.ui.px(30)

                            Label {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: root.ui.px(5)

                                // Tal como lo escribiste en tu configuración.
                                text: modelData.title
                                color: Theme.glass.contentMuted
                                font.pixelSize: root.ui.text(10)
                                font.letterSpacing: 0.8
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    // ── Un atajo ──
                    Component {
                        id: row

                        Rectangle {
                            id: line

                            width: list.width
                            implicitHeight: root.ui.px(32)

                            radius: root.ui.px(8)
                            color: hover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: Theme.motion.duration }
                            }

                            // Resaltar al pasar por encima no es decoración:
                            // en una lista de 58 filas de dos columnas, es lo
                            // que te dice qué tecla va con qué descripción.
                            HoverHandler {
                                id: hover
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: root.ui.px(8)
                                anchors.verticalCenter: parent.verticalCenter

                                width: root.keysWidth
                                spacing: root.ui.px(4)

                                Repeater {
                                    model: modelData.keys

                                    delegate: KeyCap {
                                        required property string modelData

                                        text: modelData
                                        fontSize: root.ui.text(11)
                                        padding: root.ui.px(7)
                                        contentColor: Theme.glass.content
                                    }
                                }
                            }

                            Label {
                                anchors.left: parent.left
                                anchors.leftMargin: root.ui.px(8) + root.keysWidth + root.ui.px(12)
                                anchors.right: parent.right
                                anchors.rightMargin: root.ui.px(8)
                                anchors.verticalCenter: parent.verticalCenter

                                // El detalle va detrás, separado: "Cambiar el
                                // foco · izquierda". Sin él, las cuatro
                                // flechas dirían las cuatro lo mismo.
                                text: modelData.detail !== ""
                                    ? modelData.action + "  ·  " + modelData.detail
                                    : modelData.action

                                color: Theme.glass.content
                                font.pixelSize: root.ui.text(13)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // ── El campo ──
        SearchField {
            id: search

            width: parent.width
            height: root.fieldHeight
            implicitHeight: root.fieldHeight

            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.08)

            padding: root.ui.px(12)
            fontSize: root.ui.text(13)
            contentColor: Theme.glass.content
            glyph: Theme.systemIcons.device.keyboard
            placeholder: "Buscar atajo, tecla o acción…"

            // El hueco que deja el contador a la derecha, para que el texto
            // no se le meta debajo al escribir.
            rightInset: counter.width + root.ui.px(14)

            onSearched: value => Keybinds.search(value)

            onDismissed: {
                if (search.text !== "")
                    search.clear();
                else
                    root.dismissed();
            }

            // Cuántos estás viendo de cuántos hay. Con el campo vacío los dos
            // números son el mismo, y eso también dice algo: cuántos atajos
            // tienes en total.
            Label {
                id: counter

                anchors.right: parent.right
                anchors.rightMargin: root.ui.px(14)
                anchors.verticalCenter: parent.verticalCenter

                text: Keybinds.count === Keybinds.total
                    ? Keybinds.total
                    : Keybinds.count + " de " + Keybinds.total

                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.text(12)
                font.features: { "tnum": 1 }
            }
        }
    }

    Component.onCompleted: search.focusInput()
}
