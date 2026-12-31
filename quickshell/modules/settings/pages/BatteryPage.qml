// Ajustes › Batería, como el de las MacBook:
//   - Modo de bajo consumo (Nunca, Siempre, Solo con la batería, Solo con
//     el adaptador);
//   - Salud de la batería, con (i) para los detalles y la carga optimizada;
//   - las gráficas: nivel y uso con la pantalla encendida en las últimas 24
//     horas, o uso de la batería y de la pantalla en los últimos 10 días.
//
// El estado ("Nivel de batería: 55 %") va debajo del título, en la barra de
// la ventana. La hoja de salud la pone la ventana de Ajustes.
//
// La página solo pinta. Los datos y las reglas son de BatteryHealth; aquí se
// decide nada más DÓNDE va cada marca de las gráficas.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.power
import qs.domain.session

SettingsPage {
    id: root

    Component.onCompleted: BatteryHealth.refresh()

    property string range: "day"

    readonly property var ranges: [
        { value: "day", label: "Últimas 24 horas" },
        { value: "days", label: "Últimos 10 días" }
    ]

    // ── Marcas de las gráficas ───────────────────────────────
    //
    // 24 horas: una línea cada 3 horas, con la fecha bajo la primera y bajo
    // la medianoche ("12 · 15 · 18 · 21 · 0 · 03…", como en macOS).
    readonly property var hourMarks: {
        const marks = [];
        const start = BatteryHealth.dayStart;
        const first = Math.ceil(start / 3600) * 3600;
        for (let t = first; t < start + 86400; t += 3600) {
            const hour = new Date(t * 1000).getHours();
            if (hour % 3 !== 0)
                continue;
            marks.push({
                at: (t - start) / 86400,
                text: hour === 0 ? "0" : (hour < 10 ? "0" + hour : String(hour)),
                sub: marks.length === 0 || hour === 0 ? BatteryHealth.shortDate(t) : ""
            });
        }
        return marks;
    }

    // 10 días: una línea por día, con el mes en el primero y al cambiar.
    readonly property var dayMarks: BatteryHealth.days10.map((day, index, all) => {
        const date = new Date(day.start * 1000);
        const monthChanged = index === 0 || new Date(all[index - 1].start * 1000).getMonth() !== date.getMonth();
        return {
            at: index / all.length,
            text: String(date.getDate()),
            sub: monthChanged ? BatteryHealth.months[date.getMonth()] : ""
        };
    })

    readonly property var percentMarks: [
        { at: 1, text: "100 %" }, { at: 0.5, text: "50 %" }, { at: 0, text: "0 %" }
    ]

    readonly property var minuteMarks: [
        { at: 1, text: "60 min" }, { at: 0.5, text: "30 min" }, { at: 0, text: "0 min" }
    ]

    // 10 días: el tope del eje se ajusta a lo usado (puede pasar de 100 % si
    // cargaste a media jornada), redondeado a algo que se lea bien.
    readonly property int usedTop: Math.max(100, Math.ceil(Math.max(0, ...BatteryHealth.days10.map(d => d.used)) / 50) * 50)
    readonly property int hoursTop: {
        const most = Math.max(0, ...BatteryHealth.days10.map(d => d.screen));
        return [4, 8, 12, 16, 24].find(top => most <= top) ?? 24;
    }

    // ── Modo de bajo consumo ─────────────────────────────────
    SettingsGroup {
        SettingsRow {
            title: "Modo de bajo consumo"
            subtitle: BatteryHealth.lowPowerAvailable
                ? "Baja el consumo de energía para que la batería dure más; el equipo puede ir un poco más lento."
                : "Necesita power-profiles-daemon: corre ./install.sh. Si usas TLP o auto-cpufreq, ellos ya manejan la energía y install.sh no lo instala."

            PopupButton {
                enabled: BatteryHealth.lowPowerAvailable
                options: BatteryHealth.lowPowerModes
                current: BatteryHealth.lowPowerMode
                onSelected: value => BatteryHealth.setLowPowerMode(value)
            }
        }
    }

    // ── Reposo ───────────────────────────────────────────────
    //
    // Para los equipos que no despiertan de la suspensión (ver
    // domain/session/SessionActions).
    SettingsGroup {
        footer: SessionActions.sleepWithoutSuspend
            ? "El equipo sigue encendido y gasta batería: si lo vas a guardar un rato largo, apágalo."
            : "Actívalo si tu equipo se queda colgado al despertar de la suspensión."

        ToggleRow {
            title: "Reposo sin suspender"
            subtitle: "«Reposo» bloquea y apaga la pantalla en vez de suspender el equipo."
            checked: SessionActions.sleepWithoutSuspend
            onToggled: SessionActions.setSleepWithoutSuspend(!SessionActions.sleepWithoutSuspend)
        }
    }

    // ── Salud ────────────────────────────────────────────────
    SettingsGroup {
        SettingsRow {
            title: "Salud de la batería"
            value: BatteryHealth.healthStatus

            CircleButton {
                text: "i"
                onClicked: BatteryHealth.openHealth()
            }
        }
    }

    // ── Gráficas ─────────────────────────────────────────────
    Rectangle {
        width: parent.width
        height: charts.implicitHeight + root.ui.px(28)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Column {
            id: charts

            x: root.ui.px(14)
            y: root.ui.px(14)
            width: parent.width - root.ui.px(28)
            spacing: root.ui.px(14)

            SegmentedControl {
                width: parent.width
                stretch: true
                options: root.ranges
                current: root.range
                onSelected: value => root.range = value
            }

            Column {
                width: parent.width
                spacing: root.ui.px(2)

                Label {
                    text: BatteryHealth.lastFull > 0 ? "Última carga al 100 %" : "Sin cargas al 100 % en estos 10 días"
                    color: Theme.window.text
                    font.pixelSize: root.ui.window.fontBody
                    font.weight: Font.DemiBold
                }

                Label {
                    visible: BatteryHealth.lastFull > 0
                    text: BatteryHealth.when(BatteryHealth.lastFull)
                    color: Theme.window.textMuted
                    font.pixelSize: root.ui.window.fontCaption
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.window.separator
            }

            // 24 horas
            BarChart {
                visible: root.range === "day"
                title: "Nivel de batería"
                bars: BatteryHealth.levels24
                yMarks: root.percentMarks
                xMarks: root.hourMarks
                color: Theme.colors.success
                accentColor: Theme.colors.success
            }

            BarChart {
                visible: root.range === "day"
                title: "Uso con la pantalla encendida"
                bars: BatteryHealth.usage24.map(minutes => minutes / 60)
                yMarks: root.minuteMarks
                xMarks: root.hourMarks
                color: Theme.colors.accent
            }

            // 10 días
            BarChart {
                visible: root.range === "days"
                title: "Uso de la batería"
                bars: BatteryHealth.days10.map(d => d.used / root.usedTop)
                yMarks: [
                    { at: 1, text: root.usedTop + " %" },
                    { at: 0.5, text: Math.round(root.usedTop / 2) + " %" },
                    { at: 0, text: "0 %" }
                ]
                xMarks: root.dayMarks
                color: Theme.colors.success
            }

            BarChart {
                visible: root.range === "days"
                title: "Uso con la pantalla encendida"
                bars: BatteryHealth.days10.map(d => d.screen / root.hoursTop)
                yMarks: [
                    { at: 1, text: root.hoursTop + " h" },
                    { at: 0.5, text: (root.hoursTop / 2) + " h" },
                    { at: 0, text: "0 h" }
                ]
                xMarks: root.dayMarks
                color: Theme.colors.accent
            }
        }
    }

    Label {
        width: parent.width
        leftPadding: root.ui.px(4)
        rightPadding: root.ui.px(4)
        wrapMode: Text.WordWrap
        text: "El uso con la pantalla encendida lo anota tu shell cada minuto: empieza a "
              + "llenarse desde que la instalas. El nivel viene también del historial de UPower."
        color: Theme.window.textMuted
        font.pixelSize: root.ui.window.fontCaption
    }

    Item {
        width: parent.width
        height: help.height

        CircleButton {
            id: help

            anchors.right: parent.right
            text: "?"
            onClicked: BatteryHealth.openHelp()
        }
    }
}
