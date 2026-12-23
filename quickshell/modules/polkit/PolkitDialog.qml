pragma ComponentBehavior: Bound

// La tarjeta de la contraseña, como la de macOS pero con el vidrio de tu
// shell (FloatingSurface, el de las notificaciones):
//
//        [ ícono de la app con candado ]
//   Ajustes del Sistema quiere cambiar el idioma y la región del sistema.
//          Escribe tu contraseña para permitirlo.
//               (foto) david
//         [ Contraseña                     ]
//         [ Cancelar ]      [ Permitir ]
//                     Detalles ›
//
// Enter manda, Escape cancela. Si la contraseña está mal, la tarjeta tiembla,
// se borra lo escrito y lo dice abajo. Las reglas (qué texto, cuándo se
// puede escribir) son de Authentication.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.domain.desktop
import qs.domain.session

Item {
    id: root

    property Metrics ui: Theme.metrics(0)

    // El aire alrededor de la tarjeta dentro de la ventana: para el temblor.
    readonly property real margin: root.ui.px(24)

    property bool details: false

    width: root.ui.px(340)
    height: card.height

    function send(): void {
        if (field.text === "" || Authentication.checking)
            return;
        Authentication.submit(field.text);
    }

    // Al aparecer, el cursor ya está en la contraseña. Escape cancela
    // aunque el campo no tenga el foco (mientras se revisa).
    Component.onCompleted: field.forceActiveFocus()
    focus: true
    Keys.onEscapePressed: Authentication.cancel()

    Connections {
        target: Authentication

        function onFailed() {
            field.text = "";
            field.forceActiveFocus();
            shake.restart();
        }

        function onNeedsResponseChanged() {
            if (Authentication.needsResponse)
                field.forceActiveFocus();
        }
    }

    // ── Entrada y temblor ──
    opacity: 0
    scale: 0.92
    NumberAnimation on opacity { to: 1; duration: 160; easing.type: Easing.OutCubic }
    NumberAnimation on scale { to: 1; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.3 }

    transform: Translate { id: offset }

    SequentialAnimation {
        id: shake

        // Como macOS: de lado a lado, cada vez menos.
        NumberAnimation { target: offset; property: "x"; to: -root.ui.px(14); duration: 50 }
        NumberAnimation { target: offset; property: "x"; to: root.ui.px(12); duration: 70 }
        NumberAnimation { target: offset; property: "x"; to: -root.ui.px(9); duration: 65 }
        NumberAnimation { target: offset; property: "x"; to: root.ui.px(6); duration: 60 }
        NumberAnimation { target: offset; property: "x"; to: -root.ui.px(3); duration: 55 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: 50 }
    }

    FloatingSurface {
        id: card

        width: parent.width
        height: column.implicitHeight + root.ui.px(48)
        radius: root.ui.px(22)
        liveGlass: Glass.live

        Behavior on height {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        Column {
            id: column

            x: root.ui.px(24)
            y: root.ui.px(24)
            width: parent.width - root.ui.px(48)
            spacing: root.ui.px(10)

            // ── El ícono: la app y un candado encima ──
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.ui.px(60)
                height: root.ui.px(60)

                SymbolTile {
                    anchors.centerIn: parent
                    size: root.ui.px(56)
                    icon: Authentication.app === "Ajustes del Sistema" ? Theme.systemIcons.settings
                        : Authentication.app === "Actualización de software" ? Theme.systemIcons.softwareUpdate
                        : Authentication.app === "Usuarios y grupos" ? Theme.systemIcons.users
                        : Authentication.app === "Archivos" ? Theme.systemIcons.storage.other
                        : Theme.systemIcons.lock
                    tint: Authentication.app === "Archivos" ? Theme.window.tiles.blue : Theme.window.tiles.gray
                }

                Rectangle {
                    visible: Authentication.app !== ""
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: -root.ui.px(4)
                    width: root.ui.px(26)
                    height: width
                    radius: width / 2
                    color: Theme.colors.accent
                    border.width: root.ui.px(2)
                    border.color: Theme.frame.fill

                    Icon {
                        anchors.centerIn: parent
                        icon: Theme.systemIcons.lock
                        size: root.ui.px(12)
                        color: "white"
                    }
                }
            }

            Label {
                width: parent.width
                topPadding: root.ui.px(4)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Authentication.title
                color: Theme.glass.content
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Authentication.needsResponse || Authentication.checking
                      ? "Escribe tu contraseña para permitirlo."
                      : (Authentication.supplementary || "Un momento…")
                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.window.fontBody
            }

            // ── Quién ──
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: root.ui.px(4)
                spacing: root.ui.px(8)

                Avatar {
                    anchors.verticalCenter: parent.verticalCenter
                    size: root.ui.px(24)
                    name: Authentication.userName
                    source: Authentication.userPicture
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Authentication.userName
                    color: Theme.glass.content
                    font.pixelSize: root.ui.window.fontBody
                    font.weight: Font.DemiBold
                }
            }

            // ── La contraseña ──
            Rectangle {
                width: parent.width
                height: root.ui.px(36)
                radius: root.ui.px(10)
                color: Theme.glass.tile
                border.width: field.activeFocus ? root.ui.px(2) : 1
                border.color: Authentication.failures > 0 && field.text === ""
                              ? Qt.rgba(1, 0.42, 0.38, 0.8)
                              : field.activeFocus ? Qt.alpha(Theme.colors.accent, 0.8) : Theme.glass.border
                opacity: Authentication.needsResponse || Authentication.checking ? 1 : 0.5

                TextInput {
                    id: field

                    anchors.left: parent.left
                    anchors.right: busy.visible ? busy.left : parent.right
                    anchors.leftMargin: root.ui.px(12)
                    anchors.rightMargin: root.ui.px(12)
                    anchors.verticalCenter: parent.verticalCenter

                    enabled: Authentication.needsResponse && !Authentication.checking
                    echoMode: Authentication.responseVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    color: Theme.glass.content
                    selectionColor: Theme.colors.accent
                    selectedTextColor: "white"
                    font.family: Theme.font.ui
                    font.pixelSize: root.ui.window.fontBody + 1
                    clip: true

                    onAccepted: root.send()
                    Keys.onEscapePressed: Authentication.cancel()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: field.text === ""
                        text: "Contraseña"
                        color: Theme.glass.contentMuted
                        font: field.font
                    }
                }

                Spinner {
                    id: busy

                    anchors.right: parent.right
                    anchors.rightMargin: root.ui.px(10)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Authentication.checking
                    size: root.ui.px(15)
                    color: Theme.glass.contentMuted
                }
            }

            Label {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Authentication.hint
                color: Authentication.failures > 0 ? "#ff6961" : Theme.glass.contentMuted
                font.pixelSize: root.ui.window.fontCaption + 1
            }

            // ── Botones ──
            Row {
                width: parent.width
                topPadding: root.ui.px(4)
                spacing: root.ui.px(10)

                DialogButton {
                    width: (parent.width - parent.spacing) / 2
                    text: "Cancelar"
                    onClicked: Authentication.cancel()
                }

                DialogButton {
                    width: (parent.width - parent.spacing) / 2
                    text: "Permitir"
                    primary: true
                    enabled: field.text !== "" && Authentication.needsResponse && !Authentication.checking
                    onClicked: root.send()
                }
            }

            // ── Detalles: qué se está autorizando de verdad ──
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.details ? "Ocultar detalles" : "Detalles"
                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.window.fontCaption + 1

                TapHandler {
                    onTapped: root.details = !root.details
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
            }

            Rectangle {
                visible: root.details
                width: parent.width
                height: info.implicitHeight + root.ui.px(16)
                radius: root.ui.px(8)
                color: Qt.rgba(0, 0, 0, 0.25)

                Column {
                    id: info

                    x: root.ui.px(10)
                    y: root.ui.px(8)
                    width: parent.width - root.ui.px(20)
                    spacing: root.ui.px(4)

                    Label {
                        width: parent.width
                        text: Authentication.actionId
                        color: Theme.glass.content
                        font.family: "monospace"
                        font.pixelSize: root.ui.window.fontCaption
                        wrapMode: Text.WrapAnywhere
                    }

                    Label {
                        width: parent.width
                        text: Authentication.polkitMessage
                        color: Theme.glass.contentMuted
                        font.family: "monospace"
                        font.pixelSize: root.ui.window.fontCaption
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 6
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Un botón de la tarjeta: cápsula de vidrio, o de acento si es el principal.
    component DialogButton: Rectangle {
        id: button

        property string text: ""
        property bool primary: false
        signal clicked()

        height: root.ui.px(32)
        radius: height / 2
        opacity: button.enabled ? 1 : 0.45
        color: button.primary ? Theme.colors.accent
             : (buttonHover.hovered ? Theme.glass.tileHover : Theme.glass.tile)
        border.width: button.primary ? 0 : 1
        border.color: Theme.glass.border
        scale: buttonTap.pressed ? 0.96 : 1

        Behavior on scale {
            NumberAnimation { duration: 100 }
        }

        Label {
            anchors.centerIn: parent
            text: button.text
            color: "white"
            font.pixelSize: root.ui.window.fontBody
            font.weight: button.primary ? Font.DemiBold : Font.Medium
        }

        HoverHandler {
            id: buttonHover
            enabled: button.enabled
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: buttonTap
            enabled: button.enabled
            onTapped: button.clicked()
        }
    }
}
