// MOLÉCULA: la letra sincronizada, con el estilo de Apple Music.
//
// Recibe los versos (`lines`: [{ time, text }]), cuál suena (`current`) y
// cuánto de él ya pasó (`progress`); no sabe de reproductores. Lo que hace:
//
//   - El verso que suena va en blanco, en negritas, y la lista se desliza
//     para dejarlo arriba (a `anchor` del alto), con la animación suave de
//     Apple: no salta de una línea a otra.
//   - Los demás van tenues. Los que ya pasaron, un poco más; y entre más
//     lejos del actual, más difuminados. Al pasar el ratón se quita el
//     difuminado, para poder leer adelante (Apple hace lo mismo).
//   - Un verso vacío es un silencio: tres puntos que respiran.
//   - Arriba y abajo se desvanece (una máscara), para que la letra entre y
//     salga sin cortarse en seco.
//   - Tocar un verso avisa (`lineTapped`): quien la usa decide (saltar ahí).
//
// La entrada, como Apple Music (`ready`):
//   - Mientras quien la usa no está listo (la isla todavía se estira), la
//     letra no se ve. Si se viera, cada cuadro del estirón cambiaría el
//     ancho, los versos se volverían a partir en renglones distintos y la
//     lista brincaría: eso era lo "trabado".
//   - Ya lista, la lista se coloca DE GOLPE en el verso que suena (sin
//     recorrer la canción desde el principio) y los versos suben y
//     aparecen escalonados: primero el actual, luego los de abajo.
//   - El difuminado llega después de la entrada: encender una capa por
//     verso justo cuando aparecen todos es lo que más cuesta.
//   - Al cambiar de canción, la letra vieja se va y la nueva entra igual.

import QtQuick
import QtQuick.Effects
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    readonly property Metrics ui: Theme.metrics(Screen.width)

    property var lines: []
    property int current: -1
    property real progress: 0

    property color color: Theme.island.fg
    property int fontSize: root.ui.text(17)
    // Dónde se queda el verso que suena, como fracción del alto.
    property real anchor: 0.12

    // Quien la usa ya tiene su tamaño final y quiere la letra a la vista.
    property bool ready: true

    // ── la entrada (ver arriba) ───────────────────────────────────
    // Los versos ya entraron: a partir de aquí la lista se desliza.
    property bool entered: false
    // Ya se puede difuminar.
    property bool blurred: false

    onReadyChanged: root.restage()
    onLinesChanged: root.restage()
    Component.onCompleted: root.restage()

    function restage(): void {
        root.entered = false;
        root.blurred = false;
        if (root.ready)
            stage.restart();
        else
            stage.stop();
    }

    // En el siguiente cuadro (lo justo para que la lista se acomode al
    // ancho final): de golpe al verso que suena, y a entrar. La espera de
    // verdad la pone quien la usa con `ready` (la isla, al terminar de
    // crecer).
    Timer {
        id: stage

        interval: 0
        onTriggered: {
            list.forceLayout();
            list.positionViewAtIndex(Math.max(0, root.current), ListView.Beginning);
            root.entered = true;
            blurLater.restart();
        }
    }

    Timer {
        id: blurLater

        interval: Theme.island.lyricsBlurDelay
        onTriggered: root.blurred = true
    }

    signal lineTapped(int index)

    HoverHandler {
        id: hover
    }

    // La máscara de arriba y abajo.
    Item {
        id: fade

        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.1; color: "white" }
                GradientStop { position: 0.78; color: "white" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    Item {
        id: content

        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: fade
            // Pasa en proporción al alfa de la máscara: un desvanecido suave.
            maskThresholdMin: 0.0
            maskSpreadAtMin: 1.0
        }

        ListView {
            id: list

            anchors.fill: parent
            model: root.lines
            interactive: false
            spacing: root.ui.px(10)

            currentIndex: Math.max(0, root.current)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: Math.round(list.height * root.anchor)
            preferredHighlightEnd: Math.round(list.height * root.anchor) + 1
            // Antes de entrar, sin animación: se coloca de golpe.
            highlightMoveDuration: root.entered ? 560 : 0
            highlightMoveVelocity: -1
            highlightFollowsCurrentItem: true

            // Aire abajo: el último verso también puede subir hasta su sitio.
            footer: Item {
                width: list.width
                height: list.height
            }

            delegate: Item {
                id: verse

                required property int index
                required property var modelData

                readonly property bool isCurrent: verse.index === root.current
                readonly property bool past: verse.index < root.current
                readonly property int distance: Math.abs(verse.index - Math.max(0, root.current))
                readonly property bool pause: String(verse.modelData.text).length === 0

                width: list.width
                height: verse.pause ? root.ui.px(22) : words.implicitHeight

                // La entrada: sube un poco y aparece. Los de más abajo, un
                // pelo después (más lejos, más tarde): el escalonado de Apple.
                readonly property int order: Math.max(0, verse.index - Math.max(0, root.current))
                property real enter: root.entered ? 1 : 0

                Behavior on enter {
                    NumberAnimation {
                        duration: Theme.island.lyricsEnter + Math.min(verse.order, 5) * Theme.island.lyricsStagger
                        easing.type: Easing.OutCubic
                    }
                }

                // La entrada va en el verso entero y SIN Behavior de opacidad:
                // si fuera dentro del texto, su Behavior (el del cambio de
                // verso, 380 ms) la arrastraría y la aparición tardaría casi
                // el doble de lo que dice Theme.island.lyricsEnter.
                opacity: verse.enter

                transform: Translate {
                    y: (1 - verse.enter) * root.ui.px(Theme.island.lyricsRise + Math.min(verse.order, 5) * 3)
                }

                Text {
                    id: words

                    visible: !verse.pause
                    width: parent.width
                    text: verse.modelData.text
                    wrapMode: Text.WordWrap
                    color: root.color
                    font.family: Theme.font.ui
                    font.pixelSize: root.fontSize
                    font.weight: Font.Bold
                    lineHeight: 1.05

                    // El verso que suena, un pelo más grande: crece al
                    // llegarle su turno, como en Apple Music.
                    scale: verse.isCurrent ? 1 : 0.97
                    transformOrigin: Item.Left

                    Behavior on scale {
                        NumberAnimation {
                            duration: 420
                            easing.type: Easing.OutCubic
                        }
                    }

                    opacity: verse.isCurrent ? 1 : verse.past ? 0.26 : 0.36

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 380
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                // Un silencio: tres puntos que respiran mientras dura.
                Row {
                    visible: verse.pause
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.ui.px(6)

                    Repeater {
                        model: 3

                        Rectangle {
                            required property int index

                            width: root.ui.px(7)
                            height: width
                            radius: width / 2
                            color: root.color
                            // Se van encendiendo con el silencio, como Apple.
                            opacity: verse.isCurrent ? (root.progress * 3 > index ? 1 : 0.35) : 0.3

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 300
                                }
                            }
                        }
                    }
                }

                // Lejos del actual, difuminado; nada al pasar el ratón.
                // Solo los cercanos (los lejanos ya están fuera de la vista),
                // y hasta después de la entrada.
                layer.enabled: root.blurred && !verse.isCurrent && !hover.hovered && verse.distance <= 6
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: Math.min(1, verse.distance * 0.35)
                    blurMax: root.ui.px(6)
                }

                TapHandler {
                    onTapped: root.lineTapped(verse.index)
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
