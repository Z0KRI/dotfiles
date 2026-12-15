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

        // Con menos tarjetas de las que caben, van centradas en el cajón.
        readonly property real cardsWidth: cards.count * root.ui.frame.cardWidth
                                           + Math.max(0, cards.count - 1) * root.ui.frame.cardGap
        readonly property bool overflows: cards.cardsWidth + root.ui.px(8) > cards.width

        // La rueda del ratón mueve la fila de lado (arriba/abajo o, en un
        // touchpad, de lado). Sin esto, una lista horizontal solo se mueve
        // arrastrando o con las flechas.
        WheelHandler {
            target: null
            enabled: cards.overflows
            onWheel: event => {
                const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                const first = cards.originX - cards.leftMargin;
                const last = cards.originX + cards.contentWidth + cards.rightMargin - cards.width;
                cards.contentX = Math.max(first, Math.min(last, cards.contentX - delta));
            }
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

            onClicked: MissionControl.go(card.modelData.id)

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
}
