//@ pragma DropExpensiveFonts

// VISTA PREVIA de la pantalla de bloqueo, en una ventana normal: NO bloquea
// nada. Para diseñarla sin riesgo de quedarte encerrado:
//
//   qs -p ~/.config/quickshell/lock-preview.qml
//
// Es la misma pantalla (modules/lock/LockContent) con la contraseña de
// verdad: PAM la revisa igual. Con la buena, hace la salida y vuelve a
// entrar; con una mala, tiembla.
//
// Ojo: corre como otra shell (otro id), así que no lee tus preferencias:
// sale el primer fondo de ~/Pictures/Wallpapers y la hora con los valores de
// fábrica, no necesariamente lo que elegiste en Ajustes.

import QtQuick
import Quickshell
import qs.modules.lock

ShellRoot {
    FloatingWindow {
        title: "Pantalla de bloqueo (vista previa)"
        implicitWidth: 1280
        implicitHeight: 720
        color: "black"

        LockContent {
            anchors.fill: parent
        }
    }
}
