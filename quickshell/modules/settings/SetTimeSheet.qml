// "Establecer…" de Ajustes › Fecha y hora (solo sin la hora automática):
// el calendario para elegir el día y, al lado, la hora escrita (con a.m. y
// p.m. si usas 12 horas). Establecer la manda al sistema; timedated te pide
// la contraseña.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.time

Sheet {
    id: root

    shown: DateTime.settingTime
    cardWidth: root.ui.px(480)
    cardColor: Theme.window.background

    property date day: new Date()
    property bool afternoon: false

    // "10:30" → { hours: 10, minutes: 30 } en 24 horas, o null si no vale.
    readonly property var time: {
        const match = /^\s*(\d{1,2}):(\d{2})\s*$/.exec(field.text);
        if (!match)
            return null;
        let hours = parseInt(match[1], 10);
        const minutes = parseInt(match[2], 10);
        if (minutes > 59)
            return null;
        if (DateTime.twelveHour) {
            if (hours < 1 || hours > 12)
                return null;
            hours = hours % 12 + (root.afternoon ? 12 : 0);
        } else if (hours > 23) {
            return null;
        }
        return { hours: hours, minutes: minutes };
    }

    function accept(): void {
        if (!root.time)
            return;
        const when = new Date(root.day.getFullYear(), root.day.getMonth(), root.day.getDate(),
                              root.time.hours, root.time.minutes, 0);
        DateTime.setTime(when);
    }

    onShownChanged: {
        if (!root.shown)
            return;
        const now = new Date();
        root.day = now;
        root.afternoon = now.getHours() >= 12;
        calendar.year = now.getFullYear();
        calendar.month = now.getMonth();
        field.text = Qt.formatTime(now, DateTime.twelveHour ? "h:mm" : "HH:mm");
    }

    onReturnPressed: root.accept()
    onEscapePressed: DateTime.closeSetTime()
    Component.onDestruction: DateTime.closeSetTime()

    Row {
        width: parent.width
        spacing: root.ui.px(12)

        SymbolTile {
            id: tile

            size: root.ui.px(36)
            icon: Theme.systemIcons.clock
            tint: Theme.window.tiles.gray
        }

        Column {
            width: parent.width - tile.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.ui.px(2)

            Label {
                text: "Fecha y hora"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                text: "Elige el día y escribe la hora. Se aplica a todo el equipo."
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption + 1
                wrapMode: Text.WordWrap
            }
        }
    }

    Rectangle {
        width: parent.width
        height: pickers.implicitHeight + root.ui.px(28)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Row {
            id: pickers

            anchors.centerIn: parent
            spacing: root.ui.px(28)

            CalendarView {
                id: calendar

                width: implicitWidth
                locale: Clock.locale
                firstDayOfWeek: Clock.firstDayOfWeek
                today: Clock.now
                contentColor: Theme.window.text
                selectable: true
                selected: root.day
                onPicked: day => root.day = day
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.ui.px(10)

                Rectangle {
                    width: root.ui.px(120)
                    height: root.ui.px(44)
                    radius: root.ui.px(10)
                    color: Theme.window.control
                    border.width: field.activeFocus ? 2 : 1
                    border.color: field.activeFocus ? Qt.alpha(Theme.colors.accent, 0.55) : Theme.window.controlBorder

                    TextInput {
                        id: field

                        anchors.fill: parent
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.time ? Theme.window.text : Theme.window.tiles.red
                        selectionColor: Theme.colors.accent
                        selectedTextColor: "white"
                        font.family: Theme.font.ui
                        font.pixelSize: root.ui.window.fontHero
                        font.weight: Font.Medium
                        selectByMouse: true
                        maximumLength: 5
                        validator: RegularExpressionValidator { regularExpression: /^\d{0,2}:?\d{0,2}$/ }
                        onAccepted: root.accept()
                        Keys.onEscapePressed: DateTime.closeSetTime()
                    }
                }

                SegmentedControl {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: DateTime.twelveHour
                    options: [{ value: false, label: "a.m." }, { value: true, label: "p.m." }]
                    current: root.afternoon
                    onSelected: value => root.afternoon = value
                }

                Label {
                    width: root.ui.px(120)
                    horizontalAlignment: Text.AlignHCenter
                    text: DateTime.zoneLabel
                    color: Theme.window.textMuted
                    font.pixelSize: root.ui.window.fontCaption
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    Row {
        anchors.right: parent.right
        spacing: root.ui.px(10)

        PushButton {
            width: root.ui.px(96)
            text: "Cancelar"
            onClicked: DateTime.closeSetTime()
        }

        PushButton {
            width: root.ui.px(120)
            primary: true
            enabled: root.time !== null
            text: "Establecer"
            onClicked: root.accept()
        }
    }
}
