// La tira de uso de IA: a media altura del borde derecho, pegada al marco,
// un anillo por cada CLI con sesión (Claude Code, Codex, Gemini) con lo
// lleno que va su límite más cercano. Al pasar el cursor por un anillo sale
// a su izquierda un globo con todos los límites de ese CLI; al salir de la
// tira, se va. Es la pieza "uso de IA" del lienzo Shell orgánica.
//
// Qué CLI salen en cada monitor y con qué números lo decide
// domain/ai/AiUsage: los que están corriendo, y Claude también en su página.
// Sin ninguno, la tira se guarda.
//
// Es una ventana aparte por monitor, del mismo negro que el marco y encimada
// sobre él (como el portapapeles): no toca el trazo del marco. Solo la tira
// recibe el ratón; el globo y el aire de alrededor dejan pasar los clics.
//
// Las dos piezas llevan el liquid glass de la shell. Lo dibuja el compositor
// (hyprglass, capa z0-usage en hypr/theme/config/glass.lua) debajo; aquí solo
// se aclara el negro para que se vea. Sin el plugin se quedan negras: el
// vidrio con foto es para cajones que se abren un momento, y en una tira que
// está siempre la foto se quedaría vieja.
//
// En pantalla completa no hay marco: se esconde y, si hay algún CLI en uso,
// se asoma al llevar el cursor a su lugar en el borde, como la isla.
//
// Se guarda cuando algo más ocupa el borde derecho: el Centro de control, la batería, las
// notificaciones o el portapapeles.
//
// Debajo de la tira, en el hueco de su ala de abajo, vive la pestaña de
// Ajustes: en reposo es un arquito blanco; al acercar el cursor, del negro de
// la tira brota un círculo con el engrane, fundido con ella y con el ala.
// Un clic abre Ajustes. No cambia el alto ni el ancho de la tira.
//
// Por IPC:
//   qs ipc call usage demo      datos de ejemplo de los tres CLI (alterna)
//   qs ipc call usage refresh   volver a leer ya
//   qs ipc call usage dump      los CLI de cada monitor, en JSON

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
import qs.domain.settings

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
            const out = {};
            for (const screen of Quickshell.screens)
                out[screen.name] = AiUsage.clisFor(screen);
            return JSON.stringify(out, null, 2);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData

            readonly property Metrics ui: Theme.metricsFor(win.modelData.name)

            // Los que tocan ahora, y los que se dibujan: al quedarse sin
            // ninguno, los últimos siguen puestos mientras la tira se guarda.
            readonly property var current: AiUsage.clisFor(win.modelData)
            property var clis: []

            onCurrentChanged: {
                if (win.current.length > 0)
                    win.clis = win.current;
            }
            Component.onCompleted: {
                if (win.current.length > 0)
                    win.clis = win.current;
            }
            readonly property bool single: win.clis.length === 1

            readonly property bool liveGlass: Glass.live

            // El negro del marco con esta opacidad.
            function shade(alpha: real): color {
                const c = Theme.frame.fill;
                return Qt.rgba(c.r, c.g, c.b, win.liveGlass ? alpha : 1);
            }

            screen: win.modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // Encima de la app en pantalla completa, igual que el marco.
            WlrLayershell.layer: BarVisibility.aboveFullscreen(win.modelData) ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.namespace: "z0-usage"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Solo a la derecha: el compositor la centra a lo alto.
            anchors.right: true

            // ── ¿se ve? ──
            readonly property bool busy: FramePanels.rightDrawerOn(win.modelData.name) !== ""
                                         || NotificationCenter.isOpenOn(win.modelData.name)
                                         || (ClipboardControl.shown && BarVisibility.focusedScreenName === win.modelData.name)
            readonly property bool framed: BarVisibility.framed(win.modelData)
            readonly property bool usable: win.current.length > 0 && !win.busy

            // En pantalla completa: ¿destapada por el cursor?
            property bool revealed: false

            // Escondida, pero atenta al cursor en el borde.
            readonly property bool armed: win.usable && !win.framed

            readonly property bool wanted: win.usable && (win.framed || win.revealed)

            onArmedChanged: {
                hideTimer.stop();
                win.revealed = false;
            }

            // Va en la ventana entera, como ancestro de los anillos (ver
            // topZone en FrameWindow); la máscara decide dónde siente.
            HoverHandler {
                id: edgeHover

                onHoveredChanged: {
                    if (!win.armed)
                        return;
                    if (edgeHover.hovered) {
                        hideTimer.stop();
                        win.revealed = true;
                    } else {
                        hideTimer.restart();
                    }
                }
            }

            // Lo mismo que esperan las pestañas (FrameWindow.hideDelay).
            Timer {
                id: hideTimer

                interval: 400
                onTriggered: win.revealed = false
            }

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

            visible: win.progress > 0.001 || win.armed

            // ── medidas (de esta pantalla) ──
            // Sin marco, la tira cuelga directo del borde de la pantalla.
            readonly property real edge: win.framed ? win.ui.frame.thickness : 0
            // Lo que baja la barra (y la isla cerrada), pero de lado: las tres
            // piezas salen del marco lo mismo.
            readonly property real stripWidth: win.ui.glass.barHeight
            readonly property real pad: win.ui.px(Theme.usage.pad)
            readonly property real itemHeight: win.ui.px(win.single ? Theme.usage.itemSingle : Theme.usage.item)
            readonly property real stripHeight: win.pad * 2 + win.clis.length * win.itemHeight
            readonly property real wingY: win.ui.px(Theme.usage.wingY)
            readonly property real bubbleWidth: win.ui.px(Theme.usage.bubbleWidth)
            readonly property real bubbleGap: win.ui.px(Theme.usage.bubbleGap)

            implicitWidth: Math.ceil(win.ui.frame.thickness + win.stripWidth + win.bubbleGap + win.bubbleWidth + win.ui.px(12))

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

            // Solo la tira recibe el ratón; escondida en pantalla completa,
            // una línea de su alto pegada al borde.
            readonly property int touchWidth: Math.max(win.armed ? win.ui.frame.revealStrip : 0,
                                                       Math.ceil(win.out + win.edge))

            mask: Region {
                x: win.width - win.touchWidth
                y: win.stripTop
                width: win.touchWidth
                height: win.stripHeight

                // La pestaña de Ajustes, debajo. Siempre el mismo cuadro (el
                // del círculo ya crecido): si siguiera al círculo, el cursor
                // lo perdería al encogerse.
                Region {
                    x: Math.floor(gearZone.x)
                    y: Math.floor(gearZone.y)
                    width: win.wanted ? Math.ceil(gearZone.width) : 0
                    height: win.wanted ? Math.ceil(gearZone.height) : 0
                }
            }

            // ── la pestaña de Ajustes ──
            //
            // Un círculo casi del ancho de la tira, metido en el hueco del
            // ala de abajo: asoma un poco a la izquierda de la tira y cuelga
            // bajo ella. `gear` va de 0 (solo el arquito) a 1 (el círculo).
            readonly property real gearSize: Math.round(win.stripWidth * Theme.usage.gearScale)
            readonly property real gearX: win.stripLeft + win.gearSize * 0.32
            readonly property real gearY: win.stripBottom + win.gearSize * 0.22

            property real gear: gearArea.containsMouse && win.wanted ? 1 : 0

            Behavior on gear {
                NumberAnimation {
                    duration: gearArea.containsMouse ? Theme.usage.gearOpen : Theme.usage.gearClose
                    easing.type: gearArea.containsMouse ? Easing.OutBack : Easing.OutCubic
                    easing.overshoot: 1.2
                }
            }

            // Lo que se funde con la tira: el círculo, la unión cóncava con
            // la orilla izquierda de la tira y el relleno del hueco contra el
            // ala. Van en el MISMO trazo que la tira (ver stripPath) para que
            // con vidrio no se oscurezca dos veces donde se enciman; todos
            // giran igual que ella, que así se suman (WindingFill).
            function gearPath(r, x0, b, jx, jy) {
                const g = win.gear;
                if (g < 0.05 || win.out < win.stripWidth * 0.9)
                    return "";
                const n = win.n;
                const D = win.gearSize;
                const R = D / 2 * g;
                const cx = x0 + D * 0.32;
                const cy = b + D * 0.22;
                const f = D * 0.3;

                let d = ` M${n(cx)} ${n(cy - R)} A${n(R)} ${n(R)} 0 1 0 ${n(cx)} ${n(cy + R)} `
                      + `A${n(R)} ${n(R)} 0 1 0 ${n(cx)} ${n(cy - R)} Z`;

                // Con la orilla izquierda de la tira.
                const dx = x0 - cx;
                if (R > Math.abs(dx) + 0.5) {
                    const py = cy - Math.sqrt(R * R - dx * dx);
                    const a = Math.atan2(py - cy, dx) - f / R;
                    d += ` M${n(x0)} ${n(py - f)} Q${n(x0)} ${n(py)} ${n(cx + R * Math.cos(a))} ${n(cy + R * Math.sin(a))} `
                       + `L${n(x0)} ${n(py)} Z`;
                }

                // Con el ala: se rellena el hueco entre el círculo y ella, con
                // la orilla de abajo tangente a los dos.
                if (g > 0.8) {
                    const p0 = [r - jx, b], p1 = [r - jx * 0.35, b], p2 = [r, b + jy * 0.3], p3 = [r, b + jy];
                    const at = u => {
                        const m = 1 - u;
                        return [m * m * m * p0[0] + 3 * m * m * u * p1[0] + 3 * m * u * u * p2[0] + u * u * u * p3[0],
                                m * m * m * p0[1] + 3 * m * m * u * p1[1] + 3 * m * u * u * p2[1] + u * u * u * p3[1]];
                    };
                    const slope = u => {
                        const m = 1 - u;
                        return [3 * m * m * (p1[0] - p0[0]) + 6 * m * u * (p2[0] - p1[0]) + 3 * u * u * (p3[0] - p2[0]),
                                3 * m * m * (p1[1] - p0[1]) + 6 * m * u * (p2[1] - p1[1]) + 3 * u * u * (p3[1] - p2[1])];
                    };
                    const th = 58 * Math.PI / 180;
                    const t = [cx + R * Math.cos(th), cy + R * Math.sin(th)];
                    const d1 = [Math.sin(th), -Math.cos(th)];
                    let u = 0;
                    while (u < 1 && at(u)[1] < cy + R * 1.05)
                        u += 1 / 80;
                    const w = at(u);
                    const d2 = slope(u);
                    const den = d1[0] * d2[1] - d1[1] * d2[0];
                    if (Math.abs(den) > 1e-6) {
                        const q = ((w[0] - t[0]) * d2[1] - (w[1] - t[1]) * d2[0]) / den;
                        d += ` M${n(t[0])} ${n(t[1])} Q${n(t[0] + d1[0] * q)} ${n(t[1] + d1[1] * q)} ${n(w[0])} ${n(w[1])} `
                           + `L${n(r + 1)} ${n(w[1])} L${n(r + 1)} ${n(b)} L${n(p0[0])} ${n(b - 1)} L${n(cx)} ${n(cy)} Z`;
                    }
                }
                return d;
            }

            // El arquito de reposo: un cuarto de círculo bajo la esquina de
            // la tira, donde va a brotar el círculo.
            readonly property string gearHintPath: {
                const n = win.n;
                const ra = win.gearSize * 0.4;
                const ax = win.stripLeft + win.ui.px(2);
                const ay = win.stripBottom + win.ui.px(7);
                return `M${n(ax)} ${n(ay)} A${n(ra)} ${n(ra)} 0 0 1 ${n(ax + ra)} ${n(ay + ra)}`;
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
                const c = win.ui.frame.corner * k;
                // La esquina de abajo se endereza al brotar el círculo: la
                // orilla baja recta hasta fundirse con él.
                const cb = c * (1 - Math.min(1, win.gear));
                const r = win.innerRight;
                const x0 = win.stripLeft;
                const t = win.stripTop;
                const b = win.stripBottom;
                const w = win.width;
                return `M${n(w)} ${n(t - jy)} L${n(r)} ${n(t - jy)} `
                     + `C${n(r)} ${n(t - jy * 0.3)} ${n(r - jx * 0.35)} ${n(t)} ${n(r - jx)} ${n(t)} `
                     + `L${n(x0 + c)} ${n(t)} Q${n(x0)} ${n(t)} ${n(x0)} ${n(t + c)} `
                     + `L${n(x0)} ${n(b - cb)} Q${n(x0)} ${n(b)} ${n(x0 + cb)} ${n(b)} `
                     + `L${n(r - jx)} ${n(b)} C${n(r - jx * 0.35)} ${n(b)} ${n(r)} ${n(b + jy * 0.3)} ${n(r)} ${n(b + jy)} `
                     + `L${n(w)} ${n(b + jy)} Z`
                     + win.gearPath(r, x0, b, jx, jy);
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    // Como los cajones, pero de lado: negro en el marco y
                    // vidrio hacia la orilla libre. Sigue a la tira al salir.
                    fillGradient: LinearGradient {
                        x1: win.stripLeft
                        x2: win.innerRight

                        GradientStop { position: 0; color: win.shade(Theme.glass.glassLiveEdgeAlpha) }
                        GradientStop { position: 1; color: win.shade(1) }
                    }
                    strokeColor: "transparent"
                    strokeWidth: 0
                    // La tira y el círculo de Ajustes se SUMAN (por defecto
                    // un trazo encima de otro se resta).
                    fillRule: ShapePath.WindingFill

                    PathSvg {
                        path: win.stripPath
                    }
                }

                // El arquito de Ajustes: se apaga al brotar el círculo.
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(1, 1, 1, win.contentOpacity * Math.max(0, 1 - win.gear * 2))
                    strokeWidth: win.ui.px(Theme.usage.gearHintStroke * 10) / 10
                    capStyle: ShapePath.RoundCap

                    PathSvg {
                        path: win.gearHintPath
                    }
                }
            }

            // El engrane y la zona que lo despierta.
            Item {
                id: gearZone

                x: win.innerRight - win.stripWidth - win.gearSize * 0.24
                y: win.stripBottom - win.gearSize * 0.12
                width: win.gearSize * 1.16
                height: win.gearSize * 0.9

                Icon {
                    x: win.gearX - gearZone.x - width / 2
                    y: win.gearY - gearZone.y - height / 2
                    icon: Theme.systemIcons.settings
                    size: Math.round(win.gearSize * 0.5)
                    color: Theme.glass.content
                    opacity: Math.max(0, Math.min(1, (win.gear - 0.4) / 0.5))
                    scale: 0.6 + 0.4 * Math.min(1, win.gear)
                }

                MouseArea {
                    id: gearArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsControl.open("")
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

            // El logo de cada CLI; sin logo, el anillo lleva su `mark` (letras).
            readonly property var logos: ({
                claude: Theme.systemIcons.aiClaude,
                codex: Theme.systemIcons.aiChatGpt,
                gemini: Theme.systemIcons.aiGemini
            })

            function toneOf(level) {
                return level === "high" ? Theme.usage.high
                     : level === "mid" ? Theme.usage.mid
                     : Theme.usage.low;
            }

            Column {
                id: rings

                // Centrados contando el grosor del marco, como los botones de
                // la barra: es todo el mismo negro.
                x: win.innerRight - win.stripWidth + (1 - win.contentOpacity) * win.ui.px(10)
                y: win.stripTop + win.pad
                width: win.stripWidth + win.edge
                opacity: win.contentOpacity

                Repeater {
                    model: win.clis.length

                    delegate: Item {
                        id: slot

                        required property int index

                        readonly property var cli: win.clis[slot.index] ?? null
                        readonly property string logo: win.logos[slot.cli?.id] ?? ""
                        readonly property bool lit: win.hot === slot.index

                        width: rings.width
                        height: win.itemHeight

                        // El realce al pasar el cursor.
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - win.ui.px(4)
                            height: parent.height
                            radius: win.ui.px(10)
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

                                // Los logos vienen centrados en su cuadro.
                                // Sin redondear a píxel entero: tan chico,
                                // medio píxel ya se ve chueco en el anillo. Y
                                // como curva: la forma normal de pintar texto
                                // empasta los trazos finos a este tamaño.
                                Icon {
                                    anchors.centerIn: parent
                                    anchors.alignWhenCentered: false
                                    icon: slot.logo
                                    size: win.ui.px(Theme.usage.logo)
                                    renderType: Text.CurveRendering
                                    color: Theme.glass.content
                                }

                                Label {
                                    anchors.centerIn: parent
                                    visible: slot.logo === ""
                                    text: slot.cli ? slot.cli.mark : ""
                                    color: Theme.glass.content
                                    font.pixelSize: win.ui.text(9)
                                    font.weight: Font.Bold
                                    elide: Text.ElideNone
                                }
                            }

                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: slot.cli ? slot.cli.percent + " %" : ""
                                color: Theme.glass.content
                                font.pixelSize: win.ui.text(10)
                                font.weight: Font.DemiBold
                                elide: Text.ElideNone
                            }

                            // Con un solo CLI: cuánto falta para el reinicio.
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: win.single && text !== ""
                                text: slot.cli ? slot.cli.remaining : ""
                                color: Qt.rgba(1, 1, 1, 0.86)   // sobre vidrio claro, el gris se pierde
                                font.pixelSize: win.ui.text(10)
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
                        // Como las demás piezas sueltas (FloatingSurface).
                        fillGradient: LinearGradient {
                            y1: win.bubbleTop
                            y2: win.bubbleTop + win.bubbleHeight

                            GradientStop { position: 0; color: win.shade(Theme.glass.floatingLiveTop) }
                            GradientStop { position: 1; color: win.shade(Theme.glass.floatingLiveBottom) }
                        }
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
                                color: Qt.rgba(1, 1, 1, 0.86)   // sobre vidrio claro, el gris se pierde
                                font.pixelSize: win.ui.text(11)
                            }
                        }
                    }
                }
            }
        }
    }
}
