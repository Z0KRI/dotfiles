// La hoja de "Añadir cuenta…": conecta una cuenta de Google Drive. Pide lo
// mínimo: con la primera, el ID y el secreto de tu app de Google; con las
// demás, solo un nombre para distinguirlas (la app es la misma).
//
// El «?» abre la guía con los pasos para conseguir el ID y el secreto.
//
// Qué hace falta y los mensajes viven en domain/gdrive/GDrive; aquí solo se
// acomodan. El inicio de sesión pasa en el navegador, no aquí.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.gdrive

Sheet {
    id: root

    shown: GDrive.adding
    cardWidth: root.ui.px(440)

    readonly property bool ready: !GDrive.busy
        && (!GDrive.needsName || nameField.text.trim() !== "")
        && (!GDrive.needsClient || (idField.text.trim() !== "" && secretField.text.trim() !== ""))

    function open(): void {
        nameField.text = "";
        idField.text = "";
        secretField.text = "";
        (GDrive.needsName ? nameField : idField).forceActiveFocus();
    }

    function submit(): void {
        if (root.ready)
            GDrive.add(nameField.text, idField.text, secretField.text);
    }

    // Al cerrarse no se queda el secreto en el campo.
    onShownChanged: {
        if (root.shown)
            root.open();
        else
            secretField.text = "";
    }

    // Cerrar Ajustes a medio camino = cancelar.
    Component.onDestruction: GDrive.cancelAdd()

    onReturnPressed: root.submit()
    onEscapePressed: GDrive.cancelAdd()

    Row {
        width: parent.width
        spacing: root.ui.px(12)

        SymbolTile {
            id: tile

            size: root.ui.px(36)
            icon: Theme.systemIcons.externalDrive
            tint: Theme.window.tiles.green
        }

        Column {
            width: parent.width - tile.width - parent.spacing
            spacing: root.ui.px(3)

            Label {
                width: parent.width
                text: "Añadir cuenta de Google Drive"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
                font.weight: Font.DemiBold
            }

            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                text: GDrive.busy
                    ? "Termina de iniciar sesión en el navegador. Si ya entraste con otra cuenta, elige ahí la que quieres."
                    : GDrive.needsClient
                        ? "Necesitas el ID y el secreto de tu app de Google. Pulsa ? para ver cómo crearla."
                        : "Se abrirá el navegador para que inicies sesión en Google."
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
            }
        }
    }

    SettingsGroup {
        visible: GDrive.needsName || GDrive.needsClient

        SettingsRow {
            visible: GDrive.needsName
            title: "Nombre"

            TextField {
                id: nameField

                Layout.preferredWidth: root.ui.px(260)
                Layout.preferredHeight: root.ui.px(24)
                enabled: !GDrive.busy
                placeholder: "trabajo, escuela…"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
                horizontalAlignment: TextInput.AlignRight
                maximumLength: 24
                onAccepted: root.submit()
                Keys.onEscapePressed: GDrive.cancelAdd()
            }
        }

        SettingsRow {
            visible: GDrive.needsClient
            title: "ID de cliente"

            TextField {
                id: idField

                Layout.preferredWidth: root.ui.px(260)
                Layout.preferredHeight: root.ui.px(24)
                enabled: !GDrive.busy
                placeholder: "….apps.googleusercontent.com"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
                horizontalAlignment: TextInput.AlignRight
                inputMethodHints: Qt.ImhNoPredictiveText
                onAccepted: root.submit()
                Keys.onEscapePressed: GDrive.cancelAdd()
            }
        }

        SettingsRow {
            visible: GDrive.needsClient
            title: "Secreto"

            TextField {
                id: secretField

                Layout.preferredWidth: root.ui.px(260)
                Layout.preferredHeight: root.ui.px(24)
                enabled: !GDrive.busy
                placeholder: "Obligatorio"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
                horizontalAlignment: TextInput.AlignRight
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                onAccepted: root.submit()
                Keys.onEscapePressed: GDrive.cancelAdd()
            }
        }
    }

    Label {
        visible: GDrive.addError !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: GDrive.addError
        color: Theme.window.destructive
        font.pixelSize: root.ui.window.fontCaption + 1
    }

    Item {
        width: parent.width
        height: buttons.height + root.ui.px(2)

        CircleButton {
            anchors.left: parent.left
            anchors.verticalCenter: buttons.verticalCenter
            text: "?"
            onClicked: GDrive.openGuide()
        }

        Row {
            id: buttons

            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: root.ui.px(10)

            PushButton {
                width: root.ui.px(96)
                text: "Cancelar"
                onClicked: GDrive.cancelAdd()
            }

            PushButton {
                width: root.ui.px(130)
                primary: true
                enabled: root.ready
                text: GDrive.busy ? "Esperando…" : "Iniciar sesión"
                onClicked: root.submit()
            }
        }
    }
}
