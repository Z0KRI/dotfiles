// Lo que va dentro de Mission Control: una tarjeta vertical por escritorio
// del monitor enfocado, con el fondo de pantalla de fondo y sus ventanas
// encima (una por app: su ícono y su nombre). Debajo, las apps unidas con
// « + » (MissionControl arma el texto).
//
// La selección empieza en el escritorio donde estás.
//
// Teclas:
//   ← →     moverse
//   Enter   ir a ese escritorio
//   Esc     cerrar
//
// Un clic en una tarjeta te lleva a ese escritorio.
//
// Arrastrar (te quedas donde estás; Mission Control no se cierra):
//   una ventana  sobre otra tarjeta  → la ventana se muda a ese escritorio
//   una tarjeta  sobre otra tarjeta  → los dos escritorios cambian de lugar
// Llevarlo a la orilla de la fila la desplaza; soltar fuera no hace nada.

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.desktop

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    signal dismissed()

    property int selected: MissionControl.activeIndex

    // ── arrastrar ─────────────────────────────────────────────────
    // Lo que va en la mano: null, o { kind: "desk" | "window", from (índice
    // de la tarjeta de origen), deskId, address, label }.
    property var dragging: null
    property point dragPoint: Qt.point(0, 0)   // dónde va el puntero, en root
    property int dropIndex: -1                 // la tarjeta debajo; -1 = ninguna
    property int edgeDirection: 0              // -1 / 1 cerca de una orilla

    function beginDrag(what): void {
        root.dragging = what;
        root.dropIndex = -1;
    }

    // Sigue al puntero: mueve la etiqueta flotante, busca la tarjeta que
    // queda debajo y mira si estás en una orilla de la fila.
    function track(scenePoint): void {
        if (!root.dragging)
            return;
        root.dragPoint = root.mapFromItem(null, scenePoint.x, scenePoint.y);

        const local = cards.mapFromItem(root, root.dragPoint.x, root.dragPoint.y);
        const inside = local.y >= 0 && local.y <= cards.height;
        const index = inside ? cards.indexAt(local.x + cards.contentX, local.y + cards.contentY) : -1;
        root.dropIndex = index === root.dragging.from ? -1 : index;

        const edge = root.ui.px(48);
        root.edgeDirection = !inside || !cards.overflows ? 0
            : local.x < edge ? -1
            : local.x > cards.width - edge ? 1
            : 0;
    }

    function endDrag(): void {
        const what = root.dragging;
        const target = MissionControl.desks[root.dropIndex];
        root.dragging = null;
        root.dropIndex = -1;
        root.edgeDirection = 0;
        if (!what || !target)
            return;
        if (what.kind === "window")
            MissionControl.moveWindow(what.address, target.id);
        else
            MissionControl.swapDesks(what.deskId, target.id);
    }

    // Con la mano en una orilla, la fila avanza sola hacia ese lado.
    Timer {
        interval: 16
        repeat: true
        running: root.dragging !== null && root.edgeDirection !== 0
        onTriggered: {
            const first = cards.originX - cards.leftMargin;
            const last = cards.originX + cards.contentWidth + cards.rightMargin - cards.width;
            cards.contentX = Math.max(first, Math.min(last, cards.contentX + root.edgeDirection * root.ui.px(10)));
        }
    }

    function move(delta): void {
        const count = MissionControl.desks.length;
        if (count === 0)
            return;
        root.selected = Math.max(0, Math.min(count - 1, root.selected + delta));
        cards.positionViewAtIndex(root.selected, ListView.Contain);
    }

    Component.onCompleted: {
        // La selección deja de seguir al escritorio activo: desde aquí la
        // mueven las flechas.
        root.selected = MissionControl.activeIndex;
        cards.positionViewAtIndex(root.selected, ListView.Contain);
        root.forceActiveFocus();
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Left:
            root.move(-1);
            event.accepted = true;
            break;
        case Qt.Key_Right:
            root.move(1);
            event.accepted = true;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter: {
            const desk = MissionControl.desks[root.selected];
            if (desk)
                MissionControl.go(desk.id);
            event.accepted = true;
            break;
        }
        case Qt.Key_Escape:
            root.dismissed();
            event.accepted = true;
            break;
        }
    }

    ListView {
        id: cards

        x: root.ui.frame.deckSide - root.ui.px(4)
        y: root.ui.frame.deckEnd - root.ui.px(4)
        width: parent.width - (root.ui.frame.deckSide - root.ui.px(4)) * 2
        height: root.ui.frame.cardHeight + root.ui.px(10) + root.ui.frame.cardLabel + root.ui.px(8)

        orientation: ListView.Horizontal
        spacing: root.ui.frame.cardGap
        leftMargin: cards.overflows ? root.ui.px(4) : (cards.width - cards.cardsWidth) / 2
        rightMargin: root.ui.px(4)
        topMargin: root.ui.px(4)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // Arrastrar es para mover ventanas y escritorios, no la fila: la
        // fila se mueve con la rueda, las flechas o llevando algo a la orilla.
        interactive: false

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

        model: MissionControl.desks

        delegate: DeckCard {
            id: card

            required property var modelData
            required property int index

            source: Wallpapers.source
            label: card.modelData.label
            chosen: card.index === root.selected
            dropTarget: root.dragging !== null && root.dropIndex === card.index

            // La tarjeta que llevas en la mano se queda tenue en su lugar.
            opacity: root.dragging && root.dragging.kind === "desk" && root.dragging.from === card.index ? 0.4 : 1

            onClicked: MissionControl.go(card.modelData.id)

            // Arrastrar la tarjeta entera: cambia este escritorio de lugar
            // con el de la tarjeta donde la sueltes.
            DragHandler {
                id: deskDrag

                target: null
                onActiveChanged: {
                    if (deskDrag.active)
                        root.beginDrag({ kind: "desk", from: card.index, deskId: card.modelData.id,
                                         address: "", label: card.modelData.label });
                    else
                        root.endDrag();
                }
                onCentroidChanged: {
                    if (deskDrag.active)
                        root.track(deskDrag.centroid.scenePosition);
                }
            }

            // Las ventanas, apiladas al centro. Altas como en el lienzo si
            // caben; con muchas, se encogen para no salirse.
            Column {
                id: windows

                readonly property int count: card.modelData.windows.length
                readonly property real each: windows.count > 0
                    ? Math.min(root.ui.px(74), (root.ui.frame.cardHeight - root.ui.px(20) - (windows.count - 1) * root.ui.px(8)) / windows.count)
                    : 0

                anchors.centerIn: parent
                width: parent.width - root.ui.px(20)
                spacing: root.ui.px(8)

                Repeater {
                    model: card.modelData.windows

                    Rectangle {
                        id: mini

                        required property var modelData

                        width: windows.width
                        height: windows.each
                        radius: root.ui.px(6)
                        color: Qt.rgba(0.05, 0.06, 0.08, 0.94)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        // La que llevas en la mano se queda tenue en su lugar.
                        opacity: root.dragging && root.dragging.kind === "window"
                                 && root.dragging.address === mini.modelData.address ? 0.35 : 1

                        // Arrastrar una ventana: se muda al escritorio de la
                        // tarjeta donde la sueltes. Va antes que el arrastre de
                        // la tarjeta porque está más adentro.
                        DragHandler {
                            id: windowDrag

                            target: null
                            enabled: mini.modelData.address !== ""
                            onActiveChanged: {
                                if (windowDrag.active)
                                    root.beginDrag({ kind: "window", from: card.index, deskId: card.modelData.id,
                                                     address: mini.modelData.address, label: mini.modelData.name });
                                else
                                    root.endDrag();
                            }
                            onCentroidChanged: {
                                if (windowDrag.active)
                                    root.track(windowDrag.centroid.scenePosition);
                            }
                        }

                        readonly property string iconPath: mini.modelData.icon !== ""
                            ? Quickshell.iconPath(mini.modelData.icon, true)
                            : ""

                        Column {
                            anchors.centerIn: parent
                            spacing: root.ui.px(4)

                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: mini.iconPath !== ""
                                source: mini.iconPath
                                implicitSize: Math.min(root.ui.px(24), mini.height - root.ui.px(22))
                                asynchronous: true
                            }

                            // Sin ícono en el tema: la inicial, en un círculo.
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: mini.iconPath === ""
                                width: Math.min(root.ui.px(24), mini.height - root.ui.px(22))
                                height: width
                                radius: width / 2
                                color: Qt.rgba(1, 1, 1, 0.16)

                                Label {
                                    anchors.centerIn: parent
                                    text: mini.modelData.name.charAt(0).toUpperCase()
                                    color: Theme.glass.content
                                    font.pixelSize: root.ui.text(11)
                                    font.weight: Font.Bold
                                }
                            }

                            Label {
                                id: appName

                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: mini.height >= root.ui.px(40)
                                width: Math.min(appName.implicitWidth, windows.width - root.ui.px(12))
                                text: mini.modelData.name
                                color: Theme.glass.contentMuted
                                font.pixelSize: root.ui.text(10)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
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

    // Lo que llevas en la mano: una pastilla con el nombre, pegada al puntero.
    // Va aquí y no dentro de la lista para que no la recorte su orilla.
    Rectangle {
        visible: root.dragging !== null
        x: root.dragPoint.x - width / 2
        y: root.dragPoint.y - height / 2
        width: Math.min(root.ui.frame.cardWidth * 1.4, ghostLabel.implicitWidth + root.ui.px(28))
        height: root.ui.frame.cardLabel
        radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.88)
        border.width: 1
        border.color: root.dropIndex >= 0 ? Theme.colors.accent : Qt.rgba(1, 1, 1, 0.3)

        Label {
            id: ghostLabel

            anchors.fill: parent
            anchors.leftMargin: root.ui.px(14)
            anchors.rightMargin: root.ui.px(14)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.dragging ? root.dragging.label : ""
            color: Theme.glass.content
            font.pixelSize: root.ui.text(12)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
}
