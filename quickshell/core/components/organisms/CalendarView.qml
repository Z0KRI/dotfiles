// ORGANISMO: calendario mensual al estilo macOS.
// Hoy lleva un círculo de acento; los días de otros meses se ven apagados.
//
// Con `selectable`, sirve para ELEGIR un día (Ajustes › Fecha y hora): el
// círculo de acento lo lleva el día elegido (`selected`), hoy va en color de
// acento, y un clic en un día avisa con `picked`.

import QtQuick
import QtQuick.Layouts
import qs.core.theme
import qs.core.utils
import qs.core.components.atoms
import qs.core.components.molecules

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property var locale: Qt.locale()
    property date today: new Date()
    // 0 = domingo, 1 = lunes… Por defecto, el del idioma; Ajustes › Idioma y
    // región lo puede cambiar.
    property int firstDayOfWeek: root.locale.firstDayOfWeek

    property bool selectable: false
    property date selected: root.today
    signal picked(date day)

    // Texto. El del tema por defecto; en el marco va en blanco, sobre negro.
    property color contentColor: Theme.colors.baseContent

    // Mes que se está viendo (month: 0 a 11).
    property int year: root.today.getFullYear()
    property int month: root.today.getMonth()

    readonly property int cellSize: root.ui.px(28)

    readonly property var cells: CalendarMath.monthGrid(
        root.year, root.month, root.firstDayOfWeek, root.today
    )

    readonly property string title: {
        const name = root.locale.standaloneMonthName(root.month, Locale.LongFormat);
        return name.charAt(0).toUpperCase() + name.slice(1) + " " + root.year;
    }

    // Vuelve al mes actual.
    function showToday(): void {
        root.year = root.today.getFullYear();
        root.month = root.today.getMonth();
    }

    // Avanza o retrocede meses (delta: +1 / -1).
    function shift(delta): void {
        const target = new Date(root.year, root.month + delta, 1);
        root.year = target.getFullYear();
        root.month = target.getMonth();
    }

    implicitWidth: root.cellSize * 7
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        width: parent.width
        spacing: root.ui.spacing.sm

        // Encabezado: mes y año, y flechas.
        RowLayout {
            Layout.fillWidth: true

            Label {
                Layout.fillWidth: true
                text: root.title
                color: root.contentColor
                font.weight: Font.Bold
            }

            BarItem {
                onClicked: root.shift(-1)
                Label { text: "‹"; color: root.contentColor }
            }

            BarItem {
                onClicked: root.shift(1)
                Label { text: "›"; color: root.contentColor }
            }
        }

        // Iniciales de los días: L M X J V S D.
        Row {
            Repeater {
                model: 7

                Label {
                    required property int index

                    width: root.cellSize
                    horizontalAlignment: Text.AlignHCenter
                    text: root.locale.dayName((root.firstDayOfWeek + index) % 7, Locale.NarrowFormat)
                    color: root.contentColor
                    opacity: 0.6
                    font.pixelSize: root.ui.text(11)
                }
            }
        }

        // Los 42 días.
        Grid {
            columns: 7

            Repeater {
                model: root.cells

                Item {
                    id: cell

                    required property var modelData

                    // El del círculo: hoy, o el elegido si se está eligiendo.
                    readonly property bool marked: root.selectable
                        ? CalendarMath.sameDay(cell.modelData.date, root.selected)
                        : cell.modelData.isToday

                    width: root.cellSize
                    height: root.cellSize

                    Rectangle {
                        anchors.centerIn: parent
                        width: root.cellSize - root.ui.px(4)
                        height: width
                        radius: width / 2
                        color: Theme.colors.accent
                        visible: cell.marked
                    }

                    Label {
                        id: dayLabel

                        anchors.centerIn: parent
                        text: cell.modelData.day
                        color: root.selectable && cell.modelData.isToday ? Theme.colors.accent : root.contentColor
                        opacity: cell.modelData.inMonth ? 1 : 0.35
                        font.weight: cell.modelData.isToday || cell.marked ? Font.Bold : Font.Normal
                    }

                    // El marcado cambia de color (para verse sobre el acento).
                    // Al dejar de serlo, vuelve a su color.
                    Binding {
                        target: dayLabel
                        property: "color"
                        value: Theme.colors.base100
                        when: cell.marked
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.selectable
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.picked(cell.modelData.date);
                            if (!cell.modelData.inMonth) {
                                root.year = cell.modelData.date.getFullYear();
                                root.month = cell.modelData.date.getMonth();
                            }
                        }
                    }
                }
            }
        }
    }
}