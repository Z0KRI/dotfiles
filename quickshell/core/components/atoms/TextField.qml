// ÁTOMO: el campo de texto de la shell, con placeholder.
//
// TextInput de QtQuick no trae placeholder; se lo agregamos aquí una sola
// vez. Los colores son de fábrica para fondos claros u oscuros según el tema;
// sobre vidrio, quien lo usa los cambia (color y placeholderColor), igual que
// cualquier propiedad: la instancia gana.

import QtQuick
import qs.core.theme

TextInput {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string placeholder: ""
    property color placeholderColor: Qt.alpha(root.color, 0.5)

    color: Theme.colors.baseContent
    selectionColor: Theme.colors.accent
    selectedTextColor: "#ffffff"
    // Tipografía: la misma que Label (Theme.font no tiene "family").
    font.family: Theme.font.ui
    font.pixelSize: root.ui.font.large
    verticalAlignment: TextInput.AlignVCenter
    clip: true

    // Sin autocorrección (domain/input/Autocorrect): lo que se escribe en la
    // shell son nombres de apps, archivos y direcciones, no prosa. De las dos
    // señas, la que caps-caret respeta es la de dato sensible.
    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData

    Text {
        anchors.verticalCenter: parent.verticalCenter
        // Con ancho, el elide tiene contra qué medir.
        width: parent.width
        visible: root.text === ""
        // Del mismo lado por el que se va a escribir.
        horizontalAlignment: root.horizontalAlignment
        text: root.placeholder
        color: root.placeholderColor
        font: root.font
        elide: Text.ElideRight
    }
}
