// La tira de uso de IA: a media altura del borde derecho, pegada al marco,
// un anillo por cada CLI con sesión (Claude Code, Codex, Gemini) con lo
// lleno que va su límite más cercano. Al pasar el cursor por un anillo sale
// a su izquierda un globo con todos los límites de ese CLI; al salir de la
// tira, se va. Es la pieza "uso de IA" del lienzo Shell orgánica.
//
// Qué CLI salen y con qué números lo decide domain/ai/AiUsage. Sin ninguno,
// la tira no existe.
//
// Es una ventana aparte por monitor, del mismo negro que el marco y encimada
// sobre él (como el portapapeles): no toca el trazo del marco. Solo la tira
// recibe el ratón; el globo y el aire de alrededor dejan pasar los clics.
//
// Se guarda cuando en ese monitor no hay marco (pantalla completa) o cuando
// algo más ocupa el borde derecho: el Centro de control, la batería, las
// notificaciones o el portapapeles.
//
// Por IPC:
//   qs ipc call usage demo      datos de ejemplo de los tres CLI (alterna)
//   qs ipc call usage refresh   volver a leer ya
//   qs ipc call usage dump      lo que se está dibujando, en JSON

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core.theme
import qs.core.components.atoms
import qs.domain.ai
import qs.domain.clipboard
import qs.domain.desktop
import qs.domain.notifications

Scope {
    IpcHandler {
        target: "usage"

        function demo(): void {
            AiUsage.setDemo(!AiUsage.demo);
        }
        function refresh(): void {
            AiUsage.refresh();
        }
        function dump(): string {
            return JSON.stringify(AiUsage.clis, null, 2);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData

            readonly property Metrics ui: Theme.metricsFor(win.modelData.name)
            readonly property var clis: AiUsage.clis
            readonly property bool single: win.clis.length === 1

            screen: win.modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "z0-usage"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Solo a la derecha: el compositor la centra a lo alto.
            anchors.right: true

            // ── ¿se ve? ──
            readonly property bool busy: FramePanels.rightDrawerOn(win.modelData.name) !== ""
                                         || NotificationCenter.isOpenOn(win.modelData.name)
                                         || (ClipboardControl.shown && BarVisibility.focusedScreenName === win.modelData.name)
            readonly property bool wanted: win.clis.length > 0 && BarVisibility.framed(win.modelData) && !win.busy

            // 0 guardada en el marco, 1 afuera. Sale con el rebote de los
            // cajones y se guarda sin él.
            property real progress: win.wanted ? 1 : 0

            Behavior on progress {
                NumberAnimation {
                    duration: win.wanted ? Theme.usage.showDuration : Theme.usage.hideDuration
                    easing.type: win.wanted ? Easing.OutBack : Easing.OutCubic
                    easing.overshoot: 0.65
                }
            }

            visible: win.progress > 0.001

            // ── medidas (de esta pantalla) ──
            readonly property real edge: win.ui.frame.thickness
            readonly property real stripWidth: win.ui.px(Theme.usage.stripWidth)
            readonly property real pad: win.ui.px(Theme.usage.pad)
            readonly property real itemHeight: win.ui.px(win.single ? Theme.usage.itemSingle : Theme.usage.item)
            readonly property real stripHeight: win.pad * 2 + win.clis.length * win.itemHeight
            readonly property real wingY: win.ui.px(Theme.usage.wingY)
            readonly property real bubbleWidth: win.ui.px(Theme.usage.bubbleWidth)
            readonly property real bubbleGap: win.ui.px(Theme.usage.bubbleGap)

            implicitWidth: Math.ceil(win.edge + win.stripWidth + win.bubbleGap + win.bubbleWidth + win.ui.px(12))

            // El alto no sigue al globo que toca (cambiaría al pasar de un
            // anillo a otro y la ventana brincaría): cabe el más largo.
            readonly property int maxRows: win.clis.reduce((most, cli) => Math.max(most, cli.rows.length), 0)
            implicitHeight: Math.ceil(Math.max(win.stripHeight + win.wingY * 2,
                                               win.ui.px(56) + win.maxRows * win.ui.px(62)) + win.ui.px(24))

            // Dónde queda cada cosa, en coordenadas de la ventana.
            readonly property real innerRight: win.width - win.edge          // la orilla de adentro del marco
            readonly property real stripTop: Math.round((win.height - win.stripHeight) / 2)
            readonly property real stripBottom: win.stripTop + win.stripHeight
            readonly property real out: Math.max(0, win.stripWidth * win.progress)   // cuánto asoma
            readonly property real stripLeft: win.innerRight - win.out

            // Solo la tira recibe el ratón.
            mask: Region {
                x: Math.floor(win.stripLeft)
                y: win.stripTop
                width: Math.ceil(win.out + win.edge)
                height: win.stripHeight
            }

            function n(v) {
                return Math.round(v * 10) / 10;
            }

            // ── la tira ──
            //
            // Una pestaña acostada: alas largas hacia el marco (bajan mucho,
            // entran poco, con curva cúbica) y esquinas redondas del lado de
            // la pantalla. Guardada mide 0 y sus curvas se encogen con ella.
            // Tapa también el grosor del marco, para que no quede costura.
            readonly property string stripPath: {
                if (win.out < 0.5)
                    return "M0 0";
                const n = win.n;
                const k = Math.min(1, win.out / (win.stripWidth * 0.85));
                const jx = win.ui.px(Theme.usage.wingX) * k;
                const jy = win.wingY * k;
                const c = win.ui.px(Theme.usage.corner) * k;
                const r = win.innerRight;
                const x0 = win.stripLeft;
                const t = win.stripTop;
                const b = win.stripBottom;
                const w = win.width;
                return `M${n(w)} ${n(t - jy)} L${n(r)} ${n(t - jy)} `
                     + `C${n(r)} ${n(t - jy * 0.3)} ${n(r - jx * 0.35)} ${n(t)} ${n(r - jx)} ${n(t)} `
                     + `L${n(x0 + c)} ${n(t)} Q${n(x0)} ${n(t)} ${n(x0)} ${n(t + c)} `
                     + `L${n(x0)} ${n(b - c)} Q${n(x0)} ${n(b)} ${n(x0 + c)} ${n(b)} `
                     + `L${n(r - jx)} ${n(b)} C${n(r - jx * 0.35)} ${n(b)} ${n(r)} ${n(b + jy * 0.3)} ${n(r)} ${n(b + jy)} `
                     + `L${n(w)} ${n(b + jy)} Z`;
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: Theme.frame.fill
                    strokeColor: "transparent"
                    strokeWidth: 0

                    PathSvg {
                        path: win.stripPath
                    }
                }
            }

            // ── los anillos ──

            // Cuál tiene el cursor encima (-1: ninguno), y el último que lo
            // tuvo: el globo se desvanece con su contenido puesto.
            property int hot: -1
            property int lastHot: 0

            onHotChanged: {
                if (win.hot >= 0)
                    win.lastHot = win.hot;
            }

            readonly property real contentOpacity: Math.max(0, Math.min(1, (win.progress - 0.55) / 0.4))

            function toneOf(level) {
                return level === "high" ? Theme.usage.high
                     : level === "mid" ? Theme.usage.mid
                     : Theme.usage.low;
            }

            Column {
                id: rings

                x: win.innerRight - win.stripWidth + (1 - win.contentOpacity) * win.ui.px(10)
                y: win.stripTop + win.pad
                width: win.stripWidth
                opacity: win.contentOpacity

                Repeater {
                    model: win.clis.length

                    delegate: Item {
                        id: slot

                        required property int index

                        readonly property var cli: win.clis[slot.index] ?? null
                        readonly property bool lit: win.hot === slot.index

                        width: rings.width
                        height: win.itemHeight

                        // El realce al pasar el cursor.
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - win.ui.px(6)
                            height: parent.height
                            radius: win.ui.px(12)
                            color: Qt.rgba(1, 1, 1, 0.10)
                            opacity: slot.lit ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 150 }
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: win.ui.px(2)
                            spacing: win.ui.px(3)

                            UsageRing {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: win.ui.px(Theme.usage.ring)
                                height: win.ui.px(Theme.usage.ring)
                                stroke: win.ui.px(Theme.usage.ringStroke * 10) / 10
                                track: Theme.usage.track
                                tone: win.toneOf(slot.cli ? slot.cli.level : "low")
                                value: slot.cli ? slot.cli.percent / 100 : 0

                                Label {
                                    anchors.centerIn: parent
                                    text: slot.cli ? slot.cli.mark : ""
                                    color: Theme.glass.content
                                    font.pixelSize: win.ui.text(11)
                                    font.weight: Font.Bold
                                    elide: Text.ElideNone
                                }
                            }

                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: slot.cli ? slot.cli.percent + " %" : ""
                                color: Theme.glass.content
                                font.pixelSize: win.ui.text(12)
                                font.weight: Font.DemiBold
                                elide: Text.ElideNone
                            }

                            // Con un solo CLI: cuánto falta para el reinicio.
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: win.single && text !== ""
                                text: slot.cli ? slot.cli.remaining : ""
                                color: Theme.glass.contentMuted
                                font.pixelSize: win.ui.text(11)
                                elide: Text.ElideNone
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton

                            onContainsMouseChanged: {
                                if (containsMouse)
                                    win.hot = slot.index;
                                else if (win.hot === slot.index)
                                    win.hot = -1;
                            }
                        }
                    }
                }
            }

            // Si la lista cambia con el globo abierto, que no apunte a nada.
            onClisChanged: {
                if (win.hot >= win.clis.length)
                    win.hot = -1;
                if (win.lastHot >= win.clis.length)
                    win.lastHot = 0;
            }

            // ── el globo ──
            //
            // A la izquierda de la tira, del mismo negro, con un pico que
            // apunta al anillo. No recibe el ratón.
            readonly property var bubbleCli: win.clis[win.lastHot] ?? null
            readonly property real bubbleShown: win.hot >= 0 && win.wanted ? 1 : 0

            readonly property real tipY: win.stripTop + win.pad + win.lastHot * win.itemHeight + win.ui.px(2) + win.ui.px(Theme.usage.ring) / 2
            readonly property real bubbleRight: win.innerRight - win.stripWidth - win.bubbleGap
            readonly property real bubbleLeft: win.bubbleRight - win.bubbleWidth
            readonly property real bubbleHeight: bubbleBody.implicitHeight
            readonly property real bubbleTop: Math.max(win.ui.px(4), Math.min(
                win.height - win.bubbleHeight - win.ui.px(4),
                win.tipY - Math.min(win.bubbleHeight / 2, win.ui.px(44) + win.lastHot * win.ui.px(30))))

            readonly property string bubblePath: {
                if (!win.bubbleCli)
                    return "M0 0";
                const n = win.n;
                const x0 = win.bubbleLeft;
                const x1 = win.bubbleRight;
                const y0 = win.bubbleTop;
                const y1 = y0 + win.bubbleHeight;
                const r = Math.min(win.ui.px(Theme.usage.bubbleCorner), win.bubbleHeight / 2);
                const half = win.ui.px(13);
                const tip = win.ui.px(Theme.usage.bubbleTip);
                const ty = Math.max(y0 + r + half, Math.min(y1 - r - half, win.tipY));
                return `M${n(x0 + r)} ${n(y0)} L${n(x1 - r)} ${n(y0)} Q${n(x1)} ${n(y0)} ${n(x1)} ${n(y0 + r)} `
                     + `L${n(x1)} ${n(ty - half)} Q${n(x1)} ${n(ty - half * 0.4)} ${n(x1 + tip)} ${n(ty)} `
                     + `Q${n(x1)} ${n(ty + half * 0.4)} ${n(x1)} ${n(ty + half)} `
                     + `L${n(x1)} ${n(y1 - r)} Q${n(x1)} ${n(y1)} ${n(x1 - r)} ${n(y1)} `
                     + `L${n(x0 + r)} ${n(y1)} Q${n(x0)} ${n(y1)} ${n(x0)} ${n(y1 - r)} `
                     + `L${n(x0)} ${n(y0 + r)} Q${n(x0)} ${n(y0)} ${n(x0 + r)} ${n(y0)} Z`;
            }

            Item {
                id: bubble

                anchors.fill: parent
                opacity: win.bubbleShown
                visible: bubble.opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: Theme.usage.bubbleFade }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: Theme.frame.fill
                        strokeColor: "transparent"
                        strokeWidth: 0

                        PathSvg {
                            path: win.bubblePath
                        }
                    }
                }

                Column {
                    id: bubbleBody

                    x: win.bubbleLeft
                    y: win.bubbleTop
                    width: win.bubbleWidth
                    topPadding: win.ui.px(14)
                    bottomPadding: win.ui.px(12)
                    leftPadding: win.ui.px(16)
                    rightPadding: win.ui.px(16)
                    spacing: win.ui.px(10)

                    readonly property real inner: bubbleBody.width - win.ui.px(32)

                    Label {
                        width: bubbleBody.inner
                        text: win.bubbleCli ? win.bubbleCli.name : ""
                        color: Theme.glass.content
                        font.pixelSize: win.ui.text(15)
                        font.weight: Font.Bold
                    }

                    Repeater {
                        model: win.bubbleCli ? win.bubbleCli.rows.length : 0

                        delegate: Column {
                            id: row

                            required property int index

                            readonly property var info: win.bubbleCli ? (win.bubbleCli.rows[row.index] ?? null) : null

                            width: bubbleBody.inner
                            spacing: win.ui.px(5)

                            Item {
                                width: parent.width
                                height: Math.max(rowLabel.implicitHeight, rowUsed.implicitHeight)

                                Label {
                                    id: rowLabel

                                    anchors.left: parent.left
                                    anchors.right: rowUsed.left
                                    anchors.rightMargin: win.ui.px(8)
                                    text: row.info ? row.info.label : ""
                                    color: Theme.glass.content
                                    font.pixelSize: win.ui.text(12)
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    id: rowUsed

                                    anchors.right: parent.right
                                    text: row.info ? row.info.usedText : ""
                                    color: Qt.rgba(1, 1, 1, 0.86)
                                    font.pixelSize: win.ui.text(11)
                                    elide: Text.ElideNone
                                }
                            }

                            // La barra.
                            Rectangle {
                                width: parent.width
                                height: win.ui.px(5)
                                radius: height / 2
                                color: Theme.usage.track

                                Rectangle {
                                    width: Math.max(parent.height, parent.width * (row.info ? row.info.percent / 100 : 0))
                                    height: parent.height
                                    radius: height / 2
                                    color: win.toneOf(row.info ? row.info.level : "low")
                                    visible: row.info !== null && row.info.percent > 0
                                }
                            }

                            Label {
                                width: parent.width
                                visible: text !== ""
                                text: row.info ? row.info.resetText : ""
                                color: Theme.glass.contentMuted
                                font.pixelSize: win.ui.text(11)
                            }
                        }
                    }
                }
            }
        }
    }
}
