pragma ComponentBehavior: Bound

// Hoja para ELEGIR de una lista larga con buscador: la zona horaria, un
// idioma para agregar, la región. Arriba el título, luego el buscador y la
// lista (marca ✓ la actual); Enter elige la primera, Escape o Cancelar
// cierran.
//
// No filtra nada por su cuenta: quien la usa lee `query` y le da `items` ya
// filtrados ([{ value, title, detail, trailing }]), porque cada lista busca
// distinto (las zonas por ciudad y país, los idiomas en los dos idiomas…).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms

Sheet {
    id: root

    property string icon: ""
    property color tint: Theme.window.tiles.blue
    property string title: ""
    property string subtitle: ""
    property string placeholder: "Buscar"
    property var items: []
    property var current
    property bool loading: false
    readonly property string query: search.text

    signal picked(var value)
    signal dismissed()

    cardWidth: root.ui.px(460)
    cardColor: Theme.window.background

    onShownChanged: {
        if (root.shown) {
            search.text = "";
            search.focusInput();
        }
    }

    onEscapePressed: root.dismissed()
    onReturnPressed: {
        if (root.items.length > 0)
            root.picked(root.items[0].value);
    }

    Row {
        width: parent.width
        spacing: root.ui.px(12)

        SymbolTile {
            id: tile

            size: root.ui.px(36)
            icon: root.icon
            tint: root.tint
        }

        Column {
            width: parent.width - tile.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.ui.px(2)

            Label {
                width: parent.width
                text: root.title
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Label {
                width: parent.width
                visible: root.subtitle !== ""
                text: root.subtitle
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption + 1
                wrapMode: Text.WordWrap
            }
        }
    }

    SidebarSearch {
        id: search

        width: parent.width
        placeholder: root.placeholder
        onAccepted: root.returnPressed()
    }

    SettingsGroup {
        ScrollList {
            maxHeight: root.ui.px(300)
            contentColor: Theme.window.text
            spacing: 0

            Repeater {
                // Solo con la hoja a la vista (`visible` aguanta el
                // desvanecido al cerrar). Ajustes declara tres de estas, y
                // cerradas creaban igual sus filas cada vez que se abría la
                // ventana: 120 idiomas y 144 regiones que nadie veía.
                model: root.visible ? root.items : []

                SettingsRow {
                    id: item

                    required property var modelData

                    readonly property bool isCurrent: item.modelData.value === root.current

                    title: item.modelData.title
                    subtitle: item.modelData.detail ?? ""
                    value: item.modelData.trailing ?? ""
                    clickable: true
                    onActivated: root.picked(item.modelData.value)

                    Icon {
                        visible: item.isCurrent
                        icon: Theme.systemIcons.check
                        size: root.ui.px(14)
                        color: Theme.colors.accent
                    }
                }
            }

            SettingsRow {
                visible: root.loading || root.items.length === 0
                title: root.loading ? "Cargando…" : "Sin resultados"
                subtitle: root.loading || root.query === "" ? "" : "Prueba con otro nombre."

                Spinner {
                    visible: root.loading
                    size: root.ui.px(15)
                    color: Theme.window.textMuted
                }
            }
        }
    }

    Item {
        width: parent.width
        height: cancel.height

        PushButton {
            id: cancel

            anchors.right: parent.right
            text: "Cancelar"
            onClicked: root.dismissed()
        }
    }
}
