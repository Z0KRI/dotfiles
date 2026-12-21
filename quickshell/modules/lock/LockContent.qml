pragma ComponentBehavior: Bound

// El dibujo de la pantalla de bloqueo, el mismo en cada monitor, como el de
// macOS Tahoe:
//
//                  Domingo, 20 de diciembre
//                          3:25
//
//
//
//                         (foto)
//                          david
//               [ Escribe tu contraseña   → ]
//                   Contraseña incorrecta.
//
// Encima, tu fondo de pantalla desenfocado y oscurecido.
//
// Al bloquear, el fondo se desenfoca y la hora baja a su lugar; al
// desbloquear, al revés: la hora sube y se desvanece y el fondo vuelve a
// verse nítido, y entonces se quita el bloqueo (LockScreen espera a que
// termine).
//
// Es un Item y no una ventana para que la vista previa (lock-preview.qml) lo
// pueda enseñar en una ventana normal, sin bloquear nada. Las reglas (qué
// texto, cuándo se puede escribir) son de LockScreen.

import QtQuick
import QtQuick.Effects
import qs.core.theme
import qs.core.components.atoms
import qs.domain.desktop
import qs.domain.session

Item {
    id: root

    // Mide lo que su monitor (o la ventana de la vista previa).
    readonly property Metrics ui: Theme.metrics(root.width)

    // 0 = todavía no está (o ya se fue), 1 = bloqueada y a la vista.
    property real reveal: 0

    Component.onCompleted: {
        enter.restart();
        field.forceActiveFocus();
    }

    NumberAnimation {
        id: enter

        target: root
        property: "reveal"
        to: 1
        duration: 600
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: leave

        target: root
        property: "reveal"
        to: 0
        // Un poco menos que el Timer de LockScreen (450): termina antes de
        // que se quite el bloqueo.
        duration: 400
        easing.type: Easing.InCubic
    }

    Connections {
        target: LockScreen

        function onUnlockingChanged() {
            if (LockScreen.unlocking) {
                enter.stop();
                leave.restart();
            } else if (root.reveal < 1) {
                // Solo pasa en la vista previa: la "sesión" sigue y vuelve.
                leave.stop();
                enter.restart();
                field.forceActiveFocus();
            }
        }

        function onFailed() {
            shake.restart();
            field.forceActiveFocus();
        }
    }

    // Un clic en cualquier parte devuelve el cursor al campo.
    TapHandler {
        onTapped: field.forceActiveFocus()
    }

    // ── El fondo ────────────────────────────────────────────────

    // Sin fondo de pantalla elegido: un gris muy oscuro.
    Rectangle {
        anchors.fill: parent
        color: "#141416"
    }

    Image {
        id: wallpaper

        anchors.fill: parent
        visible: false
        source: Wallpapers.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        // Decodificado al tamaño de la pantalla, no al de la imagen.
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
    }

    MultiEffect {
        anchors.fill: parent
        visible: wallpaper.status === Image.Ready
        source: wallpaper
        blurEnabled: true
        blurMax: 64
        // Del fondo nítido (el escritorio) al desenfocado, con la entrada.
        blur: 0.75 * root.reveal
        brightness: -0.18 * root.reveal
        saturation: 0.2 * root.reveal
    }

    // Arriba y abajo un poco más oscuros, para que la hora y el campo se
    // lean sobre cualquier fondo.
    Rectangle {
        anchors.fill: parent
        opacity: root.reveal
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.32) }
            GradientStop { position: 0.4; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 0.7; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.42) }
        }
    }

    // ── La fecha y la hora ──────────────────────────────────────

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        // Entra bajando; sale subiendo.
        anchors.topMargin: root.height * 0.08 - (1 - root.reveal) * root.ui.px(48)
        opacity: root.reveal
        spacing: -root.ui.px(10)

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: LockScreen.date
            color: Qt.rgba(1, 1, 1, 0.85)
            font.pixelSize: root.ui.text(24)
            font.weight: Font.DemiBold
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: LockScreen.time
            color: Qt.rgba(1, 1, 1, 0.92)
            font.pixelSize: root.ui.text(150)
            font.weight: Font.Bold
            font.letterSpacing: -root.ui.px(4)
        }
    }

    // ── Quién y la contraseña ───────────────────────────────────

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height * 0.09 - (1 - root.reveal) * root.ui.px(24)
        opacity: root.reveal
        spacing: root.ui.px(10)

        Avatar {
            anchors.horizontalCenter: parent.horizontalCenter
            size: root.ui.px(72)
            name: LockScreen.userName
            source: LockScreen.userPicture
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: LockScreen.userName
            color: "white"
            font.pixelSize: root.ui.text(17)
            font.weight: Font.DemiBold
        }

        // El campo, en su propio Item para poder temblar sin mover lo demás.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.ui.px(250)
            height: root.ui.px(36)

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

            Rectangle {
                id: pill

                anchors.fill: parent
                radius: height / 2
                color: field.activeFocus ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.16)
                border.width: 1
                border.color: LockScreen.hint !== "" ? Qt.rgba(1, 0.42, 0.38, 0.8) : Qt.rgba(1, 1, 1, 0.22)

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                TextInput {
                    id: field

                    focus: true
                    anchors.left: parent.left
                    anchors.right: action.left
                    anchors.leftMargin: root.ui.px(16)
                    anchors.rightMargin: root.ui.px(6)
                    anchors.verticalCenter: parent.verticalCenter

                    // Compartido con los demás monitores. textEdited solo
                    // salta cuando escribes tú, no cuando escribe el otro
                    // monitor: así no se pelean.
                    text: LockScreen.buffer
                    onTextEdited: LockScreen.buffer = field.text

                    // readOnly y no enabled: un campo deshabilitado suelta el
                    // foco, y el teclado se quedaría sin dónde escribir.
                    readOnly: !LockScreen.canType
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    color: "white"
                    selectionColor: Theme.colors.accent
                    selectedTextColor: "white"
                    font.family: Theme.font.ui
                    font.pixelSize: root.ui.text(15)
                    clip: true

                    onAccepted: LockScreen.submit()
                    Keys.onEscapePressed: LockScreen.clear()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: field.text === ""
                        text: "Escribe tu contraseña"
                        color: Qt.rgba(1, 1, 1, 0.6)
                        font.family: Theme.font.ui
                        font.pixelSize: field.font.pixelSize
                    }
                }

                // A la derecha: la flecha para mandar, o la ruedita mientras
                // PAM revisa.
                Item {
                    id: action

                    anchors.right: parent.right
                    anchors.rightMargin: root.ui.px(5)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.ui.px(26)
                    height: width

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        visible: LockScreen.buffer !== "" && LockScreen.canType
                        color: arrowHover.hovered ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.22)

                        Icon {
                            anchors.centerIn: parent
                            icon: Theme.systemIcons.arrowUp
                            rotation: 90
                            size: root.ui.px(13)
                            color: "white"
                        }

                        HoverHandler {
                            id: arrowHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            onTapped: LockScreen.submit()
                        }
                    }

                    Spinner {
                        anchors.centerIn: parent
                        visible: LockScreen.checking || LockScreen.unlocking
                        size: root.ui.px(15)
                        color: Qt.rgba(1, 1, 1, 0.8)
                    }
                }
            }
        }

        // Siempre ocupa su línea, para que el campo no salte al aparecer.
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: LockScreen.hint !== "" ? LockScreen.hint : " "
            color: "#ff8a84"
            font.pixelSize: root.ui.text(13)
            font.weight: Font.Medium
        }
    }
}
