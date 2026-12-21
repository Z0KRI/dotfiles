// MOLÉCULA: una carátula. La imagen con sus esquinas redondeadas; si no hay
// —no la mandaron, todavía no llega o no se pudo leer—, un cuadro con lo
// siguiente que haya, como AppBadge:
//   1. `source`: la imagen, que llena el cuadro (la carátula, la foto de
//      quien escribe).
//   2. `icon`: el ícono de la app, centrado y más chico (`iconScale`): un
//      ícono no se recorta para llenar.
//   3. `glyph`: un glifo de fuente (`glyphFamily`), el que no falla nunca. La
//      nota para música, la tele para un video, el logo de la app.
// Cuando la imagen llega, aparece encima con un fundido.
//
// `glow`: detrás, la misma carátula muy difuminada asoma por los bordes con
// sus propios colores, como en Apple Music. Solo cuando de verdad hay imagen;
// el cuadro gris no brilla.
//
// `motionSource`: un video en bucle (la carátula en movimiento) que se funde
// encima de la imagen cuando está listo, y se desvanece antes de cambiar o
// irse. `motionPlaying` lo mueve o lo deja en su cuadro. Lo dibuja
// MotionVideo, que se carga por su ruta: sin QtMultimedia instalado, solo
// no aparece.
//
// `decodeSize`: a cuántos píxeles se decodifica. Al doble de lo que se ve
// (pantallas HiDPI), no al original: una carátula de 640×640 son 1.6 MB en
// memoria para pintar 20 px. Dos carátulas con la misma imagen y el mismo
// decodeSize comparten la copia de la caché de Qt.
//
// No sabe de MPRIS ni de notificaciones: recibe la imagen, el ícono y el
// glifo.

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string source: ""
    // El icono real de la app (PNG con forma de iOS). Entre la foto y el glifo:
    // si hay foto de contacto, gana la foto; si no, este icono; si no, el glifo.
    property string appImage: ""
    property string icon: ""
    property real iconScale: 0.5
    property string glyph: Theme.systemIcons.cover.music
    property string glyphFamily: Theme.font.icon
    property real radius: root.ui.px(4)
    property int decodeSize: root.ui.px(64)
    property int glyphSize: Math.round(root.width * 0.4)

    // El cuadro de cuando no hay imagen. Por defecto, los colores de la isla.
    property color color: Theme.island.track
    property color glyphColor: Theme.island.muted

    property bool glow: false

    // La carátula en movimiento (ver arriba). "" = solo la imagen.
    property string motionSource: ""
    property bool motionPlaying: true

    // El video sigue cargado mientras se desvanece: se enciende al llegar
    // uno y se apaga cuando MotionVideo avisa que ya no se ve (`cleared`).
    property bool motionAlive: false

    onMotionSourceChanged: {
        if (root.motionSource !== "")
            root.motionAlive = true;
    }
    Component.onCompleted: root.motionAlive = root.motionSource !== ""
    property int glowRadius: root.ui.px(28)       // cuánto se difumina, en px
    property real glowOpacity: 1

    readonly property bool ready: image.status === Image.Ready
    readonly property bool hasIcon: root.icon !== "" && appIcon.status === Image.Ready
    readonly property bool hasAppImage: root.appImage !== "" && appTile.status === Image.Ready

    // ── el halo ───────────────────────────────────────────────────
    //
    // Va antes que la carátula para quedar debajo. Su fuente es una copia
    // escondida de la imagen, fuera del recorte (MultiEffect la quiere así,
    // con `visible: false`): misma imagen y mismo decodeSize, así que es la
    // MISMA copia en memoria, no otra. `autoPaddingEnabled` le da espacio
    // para salirse del cuadro.
    Image {
        id: glowSource

        anchors.fill: frame
        visible: false

        source: root.glow ? root.source : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: root.decodeSize
        sourceSize.height: root.decodeSize
    }

    MultiEffect {
        anchors.fill: frame
        visible: root.glow && glowSource.status === Image.Ready

        // Un poco más grande que la carátula: así asoma parejo por los cuatro
        // lados. Del mismo tamaño, el difuminado se queda casi todo debajo.
        scale: 1.05

        source: glowSource
        autoPaddingEnabled: true
        blurEnabled: true
        blur: 1
        blurMax: root.glowRadius
        saturation: 0.3

        // Aparece y se va con la carátula.
        opacity: root.glowOpacity * image.opacity
    }

    ClippingRectangle {
        id: frame

        anchors.fill: parent
        // Con icono real (y sin foto encima) no hay recorte ni fondo: el PNG
        // trae su forma de iOS. Si llega una foto de contacto, vuelve el
        // recorte redondeado para que la foto no quede cuadrada.
        readonly property bool showAppTile: root.hasAppImage && !root.ready
        radius: frame.showAppTile ? 0 : root.radius
        color: frame.showAppTile ? "transparent" : root.color

        IconImage {
            id: appIcon

            anchors.centerIn: parent
            implicitSize: Math.round(root.width * root.iconScale)
            visible: image.opacity < 1 && root.hasIcon && !root.hasAppImage

            source: root.icon
            asynchronous: true
        }

        Icon {
            anchors.centerIn: parent
            visible: image.opacity < 1 && !root.hasIcon && !root.hasAppImage && root.glyph !== ""
            icon: root.glyph
            font.family: root.glyphFamily
            size: root.glyphSize
            color: root.glyphColor
            centerInk: true
        }

        Image {
            id: appTile

            anchors.fill: parent
            visible: root.hasAppImage && image.opacity < 1
            source: root.appImage
            sourceSize.width: root.width * 2
            sourceSize.height: root.width * 2
            smooth: true
            mipmap: true
        }

        Image {
            id: image

            anchors.fill: parent
            source: root.source
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: root.decodeSize
            sourceSize.height: root.decodeSize

            opacity: root.ready ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Encima de la imagen y dentro del recorte redondeado. Se queda
        // cargado mientras el video se desvanece (`motionAlive`): si se
        // quitara con el `motionSource` vacío, se iría de golpe.
        Loader {
            id: motion

            anchors.fill: parent
            active: root.motionAlive
            source: Qt.resolvedUrl("../atoms/MotionVideo.qml")

            onLoaded: {
                motion.item.source = Qt.binding(() => root.motionSource);
                motion.item.playing = Qt.binding(() => root.motionPlaying);
                motion.item.cleared.connect(() => {
                    if (root.motionSource === "")
                        root.motionAlive = false;
                });
            }
        }
    }
}
