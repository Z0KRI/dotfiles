// CASO DE USO: brillo de la pantalla.
// Reglas:
//   - En un portátil se baja la luz de verdad: gasta menos batería y los
//     negros quedan más negros. Sin luz que mover (monitores de escritorio)
//     se oscurece la imagen con la gamma de hyprsunset. Nunca las dos a la vez.
//   - El deslizador va de 0 a 1, pero la pantalla nunca llega a negro: la
//     luz se queda en 5 % y la gamma en 20 %.
//   - La luz no baja en línea recta: el ojo nota mucho más los cambios en lo
//     oscuro, así que los pasos de abajo son más pequeños.
//   - Mientras arrastras se aplica como mucho cada 60 ms.
//   - Se recuerda entre reinicios y se vuelve a aplicar al iniciar.
//   - Las teclas de brillo (F1 y F2 del teclado Mac) suben o bajan un
//     dieciseisavo, los mismos 16 pasos de macOS, y avisan con `stepped` para
//     que la isla enseñe el nivel. El deslizador no avisa: ya lo estás viendo.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.system
import qs.data.hyprland

Singleton {
    id: root

    readonly property real minimum: 0.2
    readonly property real value: PreferencesRepository.brightness

    readonly property int gamma: Math.round((root.minimum + root.value * (1 - root.minimum)) * 100)

    // ¿Se mueve la luz de la pantalla, o solo se oscurece la imagen?
    readonly property bool hardware: BacklightRepository.available

    readonly property real minimumLight: 0.05
    readonly property real curve: 1.7
    readonly property int light: Math.round(BacklightRepository.maximum
        * (root.minimumLight + Math.pow(root.value, root.curve) * (1 - root.minimumLight)))

    readonly property int steps: 16

    // El nivel en porcentaje, como lo enseña la isla.
    readonly property int percent: Math.round(root.value * 100)

    signal stepped()

    function setValue(value): void {
        PreferencesRepository.brightness = Math.max(0, Math.min(1, value));
    }

    // +1 sube un paso, -1 baja uno. Redondea al paso más cercano: si el
    // deslizador te dejó en medio de dos, la tecla te lleva al siguiente.
    function step(direction): void {
        const current = Math.round(root.value * root.steps);
        root.setValue((current + (direction > 0 ? 1 : -1)) / root.steps);
        root.stepped();
    }

    // Throttle: si ya hay una aplicación en camino, no se agenda otra;
    // cuando sale, toma el valor más reciente.
    function schedule(): void {
        if (!throttle.running)
            throttle.start();
    }

    function apply(): void {
        if (!BacklightRepository.ready)
            return;
        if (root.hardware)
            BacklightRepository.setLevel(root.light);
        else
            HyprsunsetRepository.setGamma(root.gamma);
    }

    onValueChanged: root.schedule()

    Connections {
        target: BacklightRepository

        function onReadyChanged(): void {
            root.schedule();
        }
    }

    Component.onCompleted: {
        root.schedule();
        // hyprsunset arranca a la par que tu shell (autostart de Hyprland).
        // Si todavía no estaba escuchando, este segundo intento lo alcanza.
        // Es la misma regla que la luz nocturna.
        retry.start();
    }

    Timer {
        id: throttle
        interval: 60
        onTriggered: root.apply()
    }

    Timer {
        id: retry
        interval: 3000
        onTriggered: {
            root.apply();
            // Con luz de verdad la imagen va sin oscurecer: quita la gamma
            // que hubiera dejado puesta otra versión de la shell.
            if (root.hardware)
                HyprsunsetRepository.setGamma(100);
        }
    }
}
