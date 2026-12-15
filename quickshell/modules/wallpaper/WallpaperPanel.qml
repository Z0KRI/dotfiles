// Lo que va dentro del selector de fondos: una tarjeta vertical por imagen de
// ~/Pictures/Wallpapers, con su nombre (el del archivo, sin extensión).
//
// Elegir una la pone de fondo en ese momento (con fundido) y el selector se
// queda abierto, para que compares. Se cierra con un clic afuera, Enter o Esc.
//
// Teclas:
//   ← →          el fondo anterior / siguiente (se aplica al momento)
//   Enter, Esc   cerrar
//
// Con la carpeta vacía, dice dónde poner las imágenes y ofrece abrirla.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.desktop

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    signal dismissed()

    // Cuál es el de ahora en la lista.
    readonly property int currentAt: Wallpapers.current
        ? Wallpapers.list.findIndex(entry => entry.path === Wallpapers.current.path)
        : -1

    // Que se vea la tarjeta del elegido: al abrir, con las flechas, o cuando
    // la carpeta cambia. En ese último caso la lista entera es nueva y el
    // ListView vuelve al principio DESPUÉS de este aviso; por eso va con
    // callLater, para que mueva la vista cuando ya terminó de rearmarse.
    function reveal(): void {
        if (root.currentAt >= 0)
            cards.positionViewAtIndex(root.currentAt, ListView.Contain);
    }

    onCurrentAtChanged: Qt.callLater(root.reveal)

    // El teclado: el cajón se lo queda entero mientras está abierto, pero
    // hay que dárselo a este item en particular.
    Component.onCompleted: root.forceActiveFocus()

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Left:
            Wallpapers.step(-1);
            event.accepted = true;
            break;
        case Qt.Key_Right:
            Wallpapers.step(1);
            event.accepted = true;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Escape:
            root.dismissed();
            event.accepted = true;
            break;
        }
    }

    // Las tarjetas. La lista es 4 px más grande por cada lado que el hueco,
    // con ese mismo margen adentro: así el halo de la elegida no se corta
    // en las orillas.
    ListView {
        id: cards

        x: root.ui.frame.deckSide - root.ui.px(4)
        y: root.ui.frame.deckEnd - root.ui.px(4)
        width: parent.width - (root.ui.frame.deckSide - root.ui.px(4)) * 2
        height: root.ui.frame.cardHeight + root.ui.px(10) + root.ui.frame.cardLabel + root.ui.px(8)

        visible: !Wallpapers.empty
        orientation: ListView.Horizontal
        spacing: root.ui.frame.cardGap
        leftMargin: cards.overflows ? root.ui.px(4) : (cards.width - cards.cardsWidth) / 2
        rightMargin: root.ui.px(4)
        topMargin: root.ui.px(4)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // Con menos tarjetas de las que caben, van centradas en el cajón.
        readonly property real cardsWidth: cards.count * root.ui.frame.cardWidth
                                           + Math.max(0, cards.count - 1) * root.ui.frame.cardGap
        readonly property bool overflows: cards.cardsWidth + root.ui.px(8) > cards.width

        // Desplazar la fila con la rueda del ratón o con dos dedos en el
        // trackpad, hacia arriba/abajo o de lado.
        //
        // Un WheelHandler solo escucha UNA orientación (la vertical, si no
        // se le dice): por eso van dos, una por eje. Y el trackpad manda su
        // movimiento en píxeles exactos (pixelDelta); la rueda, en "muescas"
        // (angleDelta, 120 por muesca). Se usa el que venga.
        function scrollBy(event): void {
            const pixels = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
            const notches = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
            const delta = pixels !== 0 ? pixels : notches;
            const first = cards.originX - cards.leftMargin;
            const last = cards.originX + cards.contentWidth + cards.rightMargin - cards.width;
            cards.contentX = Math.max(first, Math.min(last, cards.contentX - delta));
        }

        WheelHandler {
            target: null
            enabled: cards.overflows
            orientation: Qt.Vertical
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => cards.scrollBy(event)
        }

        WheelHandler {
            target: null
            enabled: cards.overflows
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => cards.scrollBy(event)
        }

        currentIndex: -1

        model: Wallpapers.list

        delegate: DeckCard {
            id: card

            required property var modelData
            required property int index

            source: card.modelData.url
            label: card.modelData.name
            chosen: card.index === root.currentAt

            onClicked: Wallpapers.choose(card.modelData)
        }

        onCountChanged: Qt.callLater(root.reveal)
        Component.onCompleted: root.reveal()
    }

    // La barrita de desplazamiento, debajo de la fila: solo cuando hay más
    // tarjetas de las que caben. Dice dónde estás, no se arrastra.
    Rectangle {
        visible: cards.overflows && cards.visible
        x: cards.x + root.ui.px(4)
        y: cards.y + cards.height + root.ui.px(2)
        width: cards.width - root.ui.px(8)
        height: root.ui.px(4)
        radius: height / 2
        color: Theme.glass.track

        Rectangle {
            x: parent.width * Math.max(0, cards.visibleArea.xPosition)
            width: parent.width * Math.min(1, cards.visibleArea.widthRatio)
            height: parent.height
            radius: height / 2
            color: Theme.glass.content
            opacity: 0.7
        }
    }

    // ── Sin fondos ──
    Column {
        anchors.centerIn: parent
        width: parent.width - root.ui.px(80)
        visible: Wallpapers.loaded && Wallpapers.empty
        spacing: root.ui.px(10)

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            icon: Theme.systemIcons.launcher.image
            size: root.ui.px(28)
            color: Theme.glass.contentMuted
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Todavía no hay fondos"
            color: Theme.glass.content
            font.pixelSize: root.ui.font.large
            font.weight: Font.Bold
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Pon imágenes en " + Wallpapers.folder + " y aparecen aquí solas."
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.text(13)
        }

        Item { width: 1; height: root.ui.px(4) }

        ChipButton {
            anchors.horizontalCenter: parent.horizontalCenter
            height: root.ui.px(30)
            icon: Theme.systemIcons.launcher.files
            text: "Abrir la carpeta"
            onClicked: {
                Wallpapers.openFolder();
                root.dismissed();
            }
        }
    }
}
