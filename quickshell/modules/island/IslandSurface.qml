// El cuerpo de la island: las siluetas, las vistas y las animaciones que lo
// son todo — el tamaño, la entrada desde el borde, el relevo de una vista por
// otra y el partirse en dos.
//
// Ocupa la ventana entera (que mide lo justo para la isla desplegada) para
// poder centrar el cuerpo, pero lo único que recibe el ratón es `body`.
//
// ── la isla partida ───────────────────────────────────────────────
//
// Cuando dos ocupantes quieren la isla a la vez, la isla se parte: a la
// izquierda el que manda con su vista de siempre, a la derecha una pastilla
// chica con el símbolo del otro. Es lo mismo que hace la Dynamic Island con
// dos actividades.
//
// Son DOS siluetas, no una con un agujero. Un agujero obligaría a recalcular
// el trazado entero en cada fotograma mientras se abre; dos siluetas se mueven
// con dos números y cada una conserva sus alas, que es lo que hace que las dos
// parezcan colgar del mismo borde.
//
// Y se separan como dos gotas, no como dos piezas. La pastilla no aparece ni
// se estira: sale de DEBAJO del cuerpo, que la tapa entera mientras está
// junta, y se desliza a su sitio. Entre las dos, un cuello del mismo negro
// las mantiene unidas por abajo y se va adelgazando hasta romperse. Al volver,
// lo mismo al revés. Ver "el acompañante", más abajo.
//
// Y cada una tiene su propia zona de ratón. Sin eso, pasar por la pastilla de
// la derecha desplegaría la tarjeta de la izquierda.
//
// ── el vidrio ─────────────────────────────────────────────────────
//
// Solo DESPLEGADA, la isla lleva el liquid glass de los cajones: negro
// pegado al marco arriba y vidrio hacia la orilla de abajo. Plegada (el
// notch, los avisos de una línea) sigue siendo negra pareja, como el marco
// del que cuelga. El paso de una a otra va con la misma animación del
// estirón (`glassProgress`). Dos formas de poner el vidrio, como en todos
// lados: con hyprglass lo dibuja el compositor debajo (aquí solo se aclara
// el negro); sin él, una foto de la pantalla tomada al desplegarse.

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Wayland
import qs.core.theme
import qs.core.components.atoms
import qs.domain.island
import qs.domain.taildrop

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    // El ocupante que se DIBUJA. Va un poco por detrás del que manda, para que
    // la salida tenga algo que dibujar mientras se va.
    property var occupant: null

    // El acompañante que se DIBUJA, por lo mismo.
    property var partner: null

    // ¿debe estar partida AHORA? Es la verdad en vivo, sin el retraso de
    // `partner`: es lo que le dice a la pastilla que empiece a encogerse.
    property bool splitting: false

    // ¿está dentro de la pantalla?
    property bool shown: false

    // ¿esta superficie es la DUEÑA de la island?
    //
    // Hay una por pantalla y el estado de la island es uno solo. Sin esto, la
    // que no enseña nada publica un rectángulo vacío en el mismo sitio que la
    // que sí, gana la última en evaluarse, y el orden es el de
    // Quickshell.screens — que no cambia. Resultado: la barra de un monitor
    // concreto nunca resta el hueco y se queda el ratón. Fijo, no aleatorio.
    property bool owner: false

    readonly property bool expanded: root.occupant ? root.occupant.isExpanded : false

    // Lo que la feature usa de máscara: la zona entera, los dos cuerpos y el
    // hueco de en medio.
    readonly property Item body: hitArea

    // Cuánto se estira la zona sensible por debajo del notch. El notch cerrado
    // mide 32 px pegado al borde superior, que es un blanco pequeño; este
    // colchón hace que acercarse por abajo también cuente.
    readonly property int hitPadding: root.ui.px(12)

    // Dónde empieza esta superficie en la pantalla. La ventana ya no es de
    // pantalla completa, y la barra necesita el hueco en coordenadas de
    // PANTALLA, no de la ventana de la isla.
    property real originX: 0

    // Lo que baja la isla desde el borde: el grosor del marco. La isla
    // cuelga del marco como una pestaña más; sus alas empiezan donde
    // termina la franja de arriba, y su cuerpo llega a la misma altura que
    // las pestañas. En pantalla completa, sin marco, es 0: cuelga del borde.
    property real topInset: 0

    // ── el vidrio (ver arriba) ────────────────────────────────────
    //
    // `liveGlass`: el compositor pone el vidrio. Si no, `captureScreen` es
    // la pantalla de la que se toma la foto.
    property bool liveGlass: false
    property var captureScreen: null

    // De 0 (negra pareja) a 1 (vidrio). Sigue al estirón: se aclara
    // mientras se despliega y se vuelve a cerrar en negro al plegarse.
    readonly property real glassTarget: (root.expanded && root.shown) ? 1 : 0
    property real glassProgress: root.glassTarget

    Behavior on glassProgress {
        NumberAnimation {
            duration: root.glassTarget > 0 ? Theme.island.openDuration
                                            : Theme.island.closeDuration
            easing.type: Easing.OutCubic
        }
    }

    // Cuánto negro queda en la orilla de abajo, ahora mismo.
    // Con Liquid Glass apagado (Theme.solidPanels) se queda negra entera.
    readonly property real glassEdge: Theme.solidPanels ? 1
        : 1 - root.glassProgress * (1 - (root.liveGlass ? Theme.glass.glassLiveEdgeAlpha
                                                        : Theme.glass.glassEdgeAlpha))

    // La foto, solo sin hyprglass y solo mientras hay vidrio que ver. Se
    // crea al empezar a desplegarse (todavía plegada: la foto no la trae
    // abierta) y se suelta al volver a ser negra.
    Loader {
        id: backdropLoader

        active: !root.liveGlass && !Theme.solidPanels && root.captureScreen !== null
                && (root.glassTarget > 0 || root.glassProgress > 0.001)

        sourceComponent: Item {
            property alias shot: backdropShot
            property alias texture: backdropTexture

            // Del tamaño de la pantalla entera, aunque la ventana de la isla
            // sea chica: se usa solo como textura, no se ve.
            width: root.captureScreen ? root.captureScreen.width : 0
            height: root.captureScreen ? root.captureScreen.height : 0

            ScreencopyView {
                id: backdropShot

                anchors.fill: parent
                visible: false
                captureSource: root.captureScreen
                live: false

                Component.onCompleted: backdropShot.captureFrame()
            }

            MultiEffect {
                id: backdropBlur

                anchors.fill: parent
                source: backdropShot
                blurEnabled: true
                blur: Theme.glass.glassBlur
                blurMax: Theme.glass.glassBlurMax
                saturation: 0
            }

            ShaderEffectSource {
                id: backdropTexture

                sourceItem: backdropBlur
                hideSource: true
                width: 0
                height: 0
            }
        }
    }

    // ── cuánto ocupa el acompañante ───────────────────────────────
    //
    // Un solo número manda sobre partirse y volver a juntarse: de 0 a 1. Con
    // él se mueven a la vez el hueco, el ancho de la pastilla y el recentrado
    // del conjunto, y por eso parece un gesto y no tres animaciones.
    //
    // La pastilla se dibuja SIEMPRE de su ancho entero y entra escalándose, no
    // ensanchándose. Una silueta de notch necesita caber sus cuatro radios
    // (dos alas más dos esquinas); por debajo de esa anchura el trazado se
    // dobla sobre sí mismo y lo que se ve es un borrón. Escalándola, la forma
    // siempre es válida.
    readonly property int gap: root.ui.island.splitGap

    // El ancho lo declara el ocupante, pero lo escala la PANTALLA: su
    // `compactWidth` es el valor base (el contrato no importa el tema), y aquí
    // pasa por `px()` como todas las medidas. Sin esto, en un monitor con otra
    // densidad la pastilla sería la única pieza de la isla que no crece.
    readonly property int tailFull: root.partner ? root.ui.px(root.partner.compactWidth) : 0

    readonly property real splitTarget: (root.splitting && root.partner && !root.expanded) ? 1 : 0

    property real splitProgress: root.splitTarget

    // Separarse rebasa un pelo y vuelve, como abrir la isla. Volver a juntarse
    // acelera al final: la gota se deja jalar por el cuerpo.
    Behavior on splitProgress {
        NumberAnimation {
            duration: root.splitTarget > 0 ? Theme.island.splitDuration
                                            : Theme.island.closeDuration
            easing.type: root.splitTarget > 0 ? Easing.OutBack : Easing.InOutCubic
            easing.overshoot: Theme.island.openOvershoot
        }
    }

    // Lo que el conjunto crece a la derecha: el hueco más la pastilla.
    readonly property int tailSpan: Math.round(root.splitProgress * (root.gap + root.tailFull))

    // ── el hueco que la barra tiene que respetar ──────────────────
    //
    // Se calcula con el tamaño de DESTINO y no con el animado: si siguiera la
    // animación, la máscara de la barra se recalcularía en cada fotograma para
    // nada.
    readonly property rect targetRect: {
        if (!root.shown || !root.occupant)
            return Qt.rect(0, 0, 0, 0);

        const tail = (root.splitting && root.partner && !root.expanded)
            ? root.gap + root.tailFull
            : 0;

        const w = root.occupant.currentWidth + tail + root.hitPadding * 2;
        const h = root.topInset + Math.max(root.occupant.currentHeight + root.hitPadding, 48);

        return Qt.rect(root.originX + Math.round((root.width - w) / 2), 0, w, h);
    }

    // Publicar es privilegio de la dueña. Y hay que publicar también al
    // CONVERTIRSE en dueña: cuando la island salta de monitor, el rectángulo
    // no cambia de valor —mismo tamaño, misma posición, las dos pantallas son
    // de 1920— así que `onTargetRectChanged` no se dispara, y sin la segunda
    // línea el hueco se quedaría abierto en la pantalla anterior.
    onTargetRectChanged: root.publish()
    onOwnerChanged: root.publish()

    function publish(): void {
        if (root.owner)
            IslandState.bodyRect = root.targetRect;
    }

    // ── la zona ───────────────────────────────────────────────────
    //
    // Agrupa los dos cuerpos y el hueco. Es lo que la barra se resta y lo que
    // la ventana usa de máscara; el hover no se detecta aquí sino en cada
    // mitad.
    Item {
        id: hitArea

        x: Math.round((root.width - width) / 2)
        y: 0

        width: lead.width + root.tailSpan + root.hitPadding * 2
        height: Math.max(leadZone.height, tailZone.height)

        // ── soltar archivos (Taildrop) ────────────────────────────
        //
        // Arrastrar archivos a la isla abre la hoja de Taildrop, la tenga
        // quien la tenga (la música, una notificación). Va PRIMERO para
        // quedar debajo de todo: los círculos de la hoja tienen su propia
        // zona para soltar, y Qt le da el arrastre a la de más arriba. Aquí
        // solo cae lo que sueltas fuera de un círculo: se queda esperando a
        // que elijas.
        //
        // El arrastre no es ratón: el MouseArea y los HoverHandler de la isla
        // no lo ven, y por eso esto no les estorba.
        DropArea {
            anchors.fill: parent
            enabled: root.owner && Taildrop.installed

            onEntered: drag => {
                if (!drag.hasUrls) {
                    drag.accepted = false;
                    return;
                }
                drag.accept(Qt.CopyAction);
                Taildrop.dragEnter("island");
            }

            onExited: Taildrop.dragLeave("island")

            onDropped: drop => {
                drop.accept(Qt.CopyAction);
                Taildrop.drop(Taildrop.pathsFromUrls(drop.urls), null);
            }
        }

        // ── el acompañante ────────────────────────────────────────
        //
        // Va ANTES que el cuerpo que manda para quedar detrás: así, con
        // splitProgress en 0, el cuerpo la tapa entera (mismo alto, mismos
        // radios, mismo negro) y no hay nada que ocultar ni que hacer aparecer.
        //
        //   splitProgress 0   escondida bajo la orilla derecha del cuerpo
        //   splitProgress 1   en su sitio, `gap` a la derecha
        //
        // Se DESLIZA, no se escala: su silueta siempre es la de una isla
        // entera, con sus alas, y nunca se ve aplastada.

        // El cuello: lo que une las dos gotas mientras se separan. Un puente
        // del mismo negro entre el cuerpo y la pastilla, pegado arriba (al
        // marco, o al borde de la pantalla) y con el borde de abajo en curva.
        // Esa curva sube conforme se alejan —`thin` va de 0 a 1— hasta tocar
        // arriba: ahí el cuello se rompe y quedan dos islas.
        //
        // Empieza y termina un radio DENTRO de cada cuerpo, justo donde su
        // esquina de abajo empieza a redondearse. Así la curva sale de la
        // orilla plana de cada uno y no queda un piquito entre la esquina y el
        // puente.
        Shape {
            id: neck

            readonly property real x0: root.hitPadding + lead.contentX + lead.contentWidth
            readonly property real x1: tail.x + tail.contentX
            readonly property real apart: neck.x1 - neck.x0
            readonly property real reach: root.gap + lead.topRadius + tail.topRadius
            readonly property real thin: Math.max(0, Math.min(1, neck.apart / (neck.reach * 0.8)))
            readonly property real r: tail.bottomRadius

            x: 0
            y: tail.y
            width: hitArea.width
            height: tail.height

            visible: root.shown && neck.apart > 0 && neck.thin < 0.98
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.island.bg
                strokeColor: "transparent"
                strokeWidth: 0

                startX: neck.x0 - neck.r
                startY: 0

                PathLine { x: neck.x1 + neck.r; y: 0 }
                PathLine { x: neck.x1 + neck.r; y: neck.height }

                // El punto medio de esta curva queda a `height * (1 - thin)`:
                // con thin 0 el borde de abajo es recto (un solo bloque), con
                // thin 1 toca arriba (cortado).
                PathQuad {
                    x: neck.x0 - neck.r
                    y: neck.height
                    controlX: (neck.x0 + neck.x1) / 2
                    controlY: neck.height * (1 - 2 * neck.thin)
                }

                PathLine { x: neck.x0 - neck.r; y: 0 }
            }
        }

        IslandShape {
            id: tail

            x: root.hitPadding + lead.width
               + root.gap * root.splitProgress
               - tail.width * (1 - root.splitProgress)
            y: root.shown ? root.topInset : -(height + root.ui.px(8))

            width: root.tailFull > 0 ? root.tailFull : root.ui.island.compactWidth
            height: root.ui.island.closedHeight

            // Junta del todo, el cuerpo la tapa: ni se dibuja.
            visible: root.splitProgress > 0.001

            fill: Theme.island.bg
            topRadius: root.ui.island.closedTopRadius
            bottomRadius: root.ui.island.closedBottomRadius

            opacity: root.shown ? 1 : 0

            Behavior on y {
                NumberAnimation {
                    duration: root.shown ? Theme.island.enterDuration
                                         : Theme.island.exitDuration
                    easing.type: root.shown ? Easing.OutBack : Easing.InQuad
                    easing.overshoot: Theme.island.openOvershoot
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.island.exitDuration
                }
            }

            Item {
                id: tailViewport

                x: tail.contentX
                y: 0
                width: tail.contentWidth
                height: tail.height
                clip: true

                MouseArea {
                    anchors.fill: parent

                    cursorShape: root.partner && root.partner.expandable
                        ? Qt.PointingHandCursor
                        : Qt.ArrowCursor

                    onClicked: {
                        if (root.partner && !root.partner.expandOnHover)
                            root.partner.toggleExpanded();
                    }
                }

                // El símbolo llega cuando la gota ya salió (no se ve aplastado
                // contra el cuerpo) y, si cambia el acompañante —por ejemplo,
                // al intercambiarse con el que manda—, el nuevo entra con el
                // mismo relevo que la vista grande: desde tenue y un poco chico.
                Item {
                    id: tailContent

                    anchors.fill: parent

                    readonly property string key: root.partner ? root.partner.name : ""
                    onKeyChanged: tailSwap.restart()

                    opacity: Math.max(0, Math.min(1, (root.splitProgress - 0.45) / 0.4))

                    Item {
                        id: tailFace

                        anchors.fill: parent

                        // Quien trae vista propia (el reproductor, con su
                        // carátula) la usa; el resto, su símbolo.
                        Loader {
                            anchors.fill: parent
                            active: root.partner !== null && root.partner.compactView !== null
                            sourceComponent: root.partner ? root.partner.compactView : null
                        }

                        Icon {
                            anchors.centerIn: parent

                            visible: root.partner !== null && root.partner.compactView === null
                            icon: root.partner ? root.partner.compactGlyph : ""
                            size: root.ui.island.compactGlyph
                            color: Theme.island.fg

                            font.family: (root.partner && root.partner.compactGlyphFamily !== "")
                                ? root.partner.compactGlyphFamily
                                : Theme.font.icon
                        }
                    }

                    ParallelAnimation {
                        id: tailSwap

                        NumberAnimation {
                            target: tailFace
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.island.contentDuration
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            target: tailFace
                            property: "scale"
                            from: 0.8
                            to: 1
                            duration: Theme.island.contentDuration
                            easing.type: Easing.OutBack
                            easing.overshoot: Theme.island.openOvershoot
                        }
                    }
                }
            }
        }

        // ── la mitad del que manda ────────────────────────────────
        //
        // La zona es el PADRE de la silueta, y eso no es capricho de orden. Un
        // detector de hover ANCESTRO recibe el ratón aunque el contenido ponga
        // cosas por encima; uno hermano, no. Cuando el detector estaba dentro
        // del contenido, al desplegarse cambiaba la vista, el MouseArea perdía
        // el ratón y la tarjeta se cerraba sola — y al ir hacia un botón,
        // igual.
        //
        // Partida, las dos zonas se reparten el hueco de en medio por la
        // mitad: así no queda una franja muerta entre las dos donde el ratón
        // no sea de nadie.
        Item {
            id: leadZone

            x: 0
            y: 0

            width: root.hitPadding + lead.width
                   + (root.tailSpan > 0 ? Math.round(root.gap / 2) : root.hitPadding)
            height: root.topInset + lead.height + root.hitPadding

            HoverHandler {
                id: leadHover

                onHoveredChanged: {
                    if (leadHover.hovered)
                        IslandState.hoveredOccupant = root.occupant ? root.occupant.name : "";
                    else if (!tailHover.hovered)
                        IslandState.hoveredOccupant = "";
                }
            }

            IslandShape {
                id: lead

                x: root.hitPadding

                // Escondida, se va por arriba fuera de la pantalla (por detrás
                // del marco, que es del mismo negro: parece que se mete en
                // él). Este es el estado POR DEFECTO de esta island: no hay
                // píldora de reposo, así que nadie la ocupa la mayor parte del
                // tiempo.
                y: root.shown ? root.topInset : -(height + root.ui.px(8))

                // El item mide el notch entero, alas incluidas.
                width: root.occupant ? root.occupant.currentWidth : root.ui.island.minWidth
                height: root.occupant ? root.occupant.currentHeight : root.ui.island.closedHeight

                fill: Theme.island.bg

                // Desplegada, el negro se aclara hacia abajo (el vidrio).
                edgeAlpha: root.glassEdge

                topRadius: root.expanded ? root.ui.island.openTopRadius
                                         : root.ui.island.closedTopRadius
                // Plegada, el ocupante puede pedir el suyo (el aviso de
                // batería, que es más alto y necesita más redondeo).
                bottomRadius: {
                    if (root.expanded)
                        return root.ui.island.openBottomRadius;

                    const asked = root.occupant ? root.occupant.contentBottomRadius : 0;
                    return asked > 0 ? asked : root.ui.island.closedBottomRadius;
                }

                opacity: root.shown ? 1 : 0

                Behavior on y {
                    NumberAnimation {
                        duration: root.shown ? Theme.island.enterDuration
                                             : Theme.island.exitDuration
                        easing.type: root.shown ? Easing.OutBack : Easing.InQuad
                        easing.overshoot: Theme.island.openOvershoot
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.island.exitDuration
                    }
                }

                // ── el estirón ────────────────────────────────────
                //
                // Abrir y cerrar NO usan la misma curva, y eso es lo que más
                // se nota. Boring Notch abre con un muelle de amortiguación
                // 0.8 —rebasa un pelo y vuelve— y cierra con 1.0, que es justo
                // el límite sin rebote.
                Behavior on width {
                    NumberAnimation {
                        duration: root.expanded ? Theme.island.openDuration
                                                : Theme.island.closeDuration
                        easing.type: root.expanded ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: Theme.island.openOvershoot
                    }
                }

                Behavior on height {
                    NumberAnimation {
                        duration: root.expanded ? Theme.island.openDuration
                                                : Theme.island.closeDuration
                        easing.type: root.expanded ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: Theme.island.openOvershoot
                    }
                }

                Behavior on topRadius {
                    NumberAnimation {
                        duration: root.expanded ? Theme.island.openDuration
                                                : Theme.island.closeDuration
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on bottomRadius {
                    NumberAnimation {
                        duration: root.expanded ? Theme.island.openDuration
                                                : Theme.island.closeDuration
                        easing.type: Easing.OutCubic
                    }
                }

                // El vidrio con foto (sin hyprglass): el cuerpo sin las alas,
                // encima del negro y debajo del contenido. Libre a los dos
                // lados y abajo, con las esquinas de abajo de la silueta.
                LiquidGlass {
                    x: lead.contentX
                    y: 0
                    width: lead.contentWidth
                    height: lead.height

                    visible: backdropLoader.item !== null && backdropLoader.item.shot.hasContent
                             && root.glassProgress > 0.001 && width > 1 && height > 1
                    opacity: root.glassProgress

                    bothSides: true
                    backdrop: backdropLoader.item ? backdropLoader.item.texture : null
                    // Dónde cae en la pantalla: la ventana está pegada arriba
                    // y empieza en `originX`.
                    screenOrigin: Qt.point(root.originX + hitArea.x + lead.x + lead.contentX,
                                           hitArea.y + lead.y)
                    screenSize: root.captureScreen ? Qt.size(root.captureScreen.width, root.captureScreen.height)
                                                   : Qt.size(1, 1)
                    cornerRadius: lead.bottomRadius
                }

                // El hueco sin las alas. Recortado, para que una vista que
                // todavía no ha terminado de encogerse no se salga por los
                // lados.
                Item {
                    id: viewport

                    x: lead.contentX
                    y: 0
                    width: lead.contentWidth
                    height: lead.height
                    clip: true

                    // Solo para el clic y el cursor. SIN `hoverEnabled`: de
                    // eso se encarga el detector de la zona, y dos detectores
                    // compitiendo por el mismo ratón es justo lo que estaba
                    // fallando. Va antes que el Loader para quedar debajo, así
                    // que los botones del contenido se llevan sus clics
                    // primero.
                    MouseArea {
                        anchors.fill: parent

                        cursorShape: root.occupant && root.occupant.expandable
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor

                        // El clic solo sirve para quien NO se abre al pasar el
                        // ratón.
                        onClicked: {
                            if (root.occupant && !root.occupant.expandOnHover)
                                root.occupant.toggleExpanded();
                        }
                    }

                    // El relevo de una vista por otra. Sin esto, el contenido
                    // nuevo aparece entero y de golpe mientras la silueta
                    // todavía está creciendo, y eso es justo lo que delata que
                    // son dos cosas.
                    Loader {
                        id: content

                        anchors.fill: parent
                        sourceComponent: root.occupant ? root.occupant.currentView : null

                        opacity: 0
                        scale: 0.94

                        onSourceComponentChanged: {
                            content.opacity = 0;
                            content.scale = 0.94;
                        }

                        onLoaded: {
                            content.opacity = 1;
                            content.scale = 1;
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.island.contentDuration
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.island.contentDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }

        // ── la zona del acompañante ───────────────────────────────
        //
        // Solo el ratón: la silueta va arriba, detrás del cuerpo. Cubre la
        // pastilla en su sitio y la mitad del hueco que le toca.
        Item {
            id: tailZone

            x: leadZone.width
            y: 0

            width: Math.max(0, hitArea.width - leadZone.width)
            height: root.topInset + tail.height + root.hitPadding

            // Sin pastilla no hay zona: si no, un trozo invisible al lado de
            // la isla seguiría comiéndose el ratón y la tarjeta de al lado no
            // se desplegaría al acercarse por la derecha.
            visible: root.tailSpan > 0

            HoverHandler {
                id: tailHover

                onHoveredChanged: {
                    if (tailHover.hovered)
                        IslandState.hoveredOccupant = root.partner ? root.partner.name : "";
                    else if (!leadHover.hovered)
                        IslandState.hoveredOccupant = "";
                }
            }
        }
    }
}