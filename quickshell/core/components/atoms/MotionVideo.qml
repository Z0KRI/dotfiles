// ÁTOMO: un video corto en bucle, sin sonido, que aparece y se va con un
// fundido. Es la carátula en movimiento (ver CoverArt, `motionSource`).
//
// Es el ÚNICO archivo de la shell que usa QtMultimedia, y nadie lo importa
// directo: CoverArt lo carga con un Loader por su ruta. Así, si QtMultimedia
// no está instalado (qt6-multimedia), solo falla esta carga y la carátula
// fija sigue funcionando.
//
// Los cambios de video no son de golpe:
//   - Llega un video y el que se ve es ninguno: se carga y aparece en cuanto
//     tiene su primer cuadro (no antes: si no, se vería negro un momento).
//   - Cambia a otro, o a ninguno: primero se desvanece el que está y, ya
//     invisible, se cambia.

import QtQuick
import QtMultimedia

Item {
    id: root

    objectName: "motionVideo"

    // El video que se quiere ("" = ninguno).
    property string source: ""
    // Se mueve o se queda en su cuadro.
    property bool playing: true
    property int fade: 450

    // El que está cargado de verdad. Va detrás de `source`: solo se alcanza
    // cuando no se ve nada.
    property string current: ""
    // Ya pintó su primer cuadro.
    property bool hasFrame: false

    // Ya no hay video ni se ve nada: quien lo cargó puede soltarlo.
    signal cleared()

    readonly property bool shown: root.hasFrame && root.current !== "" && root.current === root.source

    opacity: root.shown ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: root.fade
            easing.type: Easing.InOutQuad
        }
    }

    onSourceChanged: root.settle()
    onOpacityChanged: root.settle()
    Component.onCompleted: root.settle()

    // Cambia `current` solo cuando ya no se ve.
    function settle(): void {
        if (root.current === root.source || root.opacity > 0.001)
            return;
        root.hasFrame = false;
        root.current = root.source;
        if (root.current === "")
            root.cleared();
    }

    MediaPlayer {
        id: player

        source: root.current
        loops: MediaPlayer.Infinite
        videoOutput: output
        // Sin audioOutput: no suena nada.

        onSourceChanged: {
            if (player.source.toString() !== "")
                player.play();
        }
    }

    // En pausa la música, el video se queda en su cuadro.
    Connections {
        target: root

        function onPlayingChanged(): void {
            if (root.current === "")
                return;
            if (root.playing)
                player.play();
            else
                player.pause();
        }
    }

    VideoOutput {
        id: output

        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }

    Connections {
        target: output.videoSink

        function onVideoFrameChanged(): void {
            if (!root.hasFrame && root.current !== "") {
                root.hasFrame = true;
                // Arrancó para tener su primer cuadro; si la música está en
                // pausa, se queda ahí.
                if (!root.playing)
                    player.pause();
            }
        }
    }
}
