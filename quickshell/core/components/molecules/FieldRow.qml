// MOLÉCULA: fila de Ajustes con un campo de texto a la derecha, alineado a
// la derecha como en macOS ("Dirección IP      192.168.1.10").
//   - `editable: false` lo deja como un valor en gris que no se puede tocar.
//   - Avisa con edited(text) en cada tecla; quién la usa guarda el texto y
//     se lo devuelve por `text`.
//   - `secret: true` para contraseñas: se ven puntos.
//   - Enter y Escape avisan con accepted() y escaped(): dentro de una hoja, el
//     campo tiene el teclado y la hoja no se entera.
//
// Es una SettingsRow: título, subtítulo y divisoria se heredan.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms

SettingsRow {
    id: root

    property string text: ""
    property string placeholder: ""
    property bool editable: true
    property int fieldWidth: root.ui.px(200)

    property bool secret: false

    signal edited(string text)
    signal accepted()
    signal escaped()

    function focusField(): void {
        field.forceActiveFocus();
    }

    TextField {
        id: field

        // Va dentro del RowLayout de la fila: el tamaño se pide así.
        Layout.preferredWidth: root.fieldWidth
        Layout.preferredHeight: root.ui.px(24)

        text: root.text
        placeholder: root.editable ? root.placeholder : ""
        readOnly: !root.editable
        color: root.editable ? Theme.window.text : Theme.window.textMuted
        font.pixelSize: root.ui.window.fontBody
        horizontalAlignment: TextInput.AlignRight

        echoMode: root.secret ? TextInput.Password : TextInput.Normal

        onTextEdited: root.edited(field.text)
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.escaped()
    }
}
