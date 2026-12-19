// ÁTOMO: la ruedita de "trabajando" (SF progress.indicator), girando.
//
// Gira solo mientras se ve. Quien la usa la esconde con `visible` (o esconde
// el grupo que la lleva), y una animación infinita escondida seguiría
// pidiendo fotogramas a la ventana.

import QtQuick
import qs.core.theme

Icon {
    id: root

    icon: Theme.systemIcons.spinner

    RotationAnimation on rotation {
        running: root.visible
        loops: Animation.Infinite
        from: 0
        to: 360
        duration: 1100
    }
}
