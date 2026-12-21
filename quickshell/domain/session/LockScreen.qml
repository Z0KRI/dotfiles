// CASO DE USO: la pantalla de bloqueo, como la de macOS Tahoe.
// Reglas:
//   - Bloquear tapa TODOS los monitores a la vez (modules/lock). Hasta que
//     desbloquees, Hyprland no enseña nada más: ni ventanas ni la barra.
//   - La contraseña la revisa PAM, nunca la shell (data/session/pam).
//   - Lo escrito es uno solo para todos los monitores: escribes en uno y en
//     los demás se ven los mismos puntos.
//   - Mientras se revisa no se puede escribir ni volver a mandar.
//   - Contraseña incorrecta: el campo tiembla, se borra y lo dice abajo.
//   - Escape borra lo escrito.
//   - Al desbloquear, primero se ve la salida (la hora sube y se desvanece)
//     y luego se quita el bloqueo.
//   - Si la shell se reinicia estando bloqueada, vuelve bloqueada
//     (LockRepository.restore).
//   - La hora en grande va sin a.m./p.m., como en macOS; de 12 o 24 horas
//     según Ajustes (Clock).

pragma Singleton

import QtQuick
import Quickshell
import qs.data.session
import qs.domain.time

Singleton {
    id: root

    readonly property bool locked: LockRepository.locked
    readonly property bool checking: LockRepository.checking

    // La contraseña aceptada: dura lo que la animación de salida.
    property bool unlocking: false

    // Lo escrito, compartido por los monitores.
    property string buffer: ""

    // Cuántas veces falló desde que se bloqueó.
    property int failures: 0
    // Un error que no es "contraseña incorrecta" (PAM no arrancó…).
    property string problem: ""

    readonly property string userName: SessionRepository.userName
    readonly property string userPicture: SessionRepository.userPicture

    // "3:25" o "15:25"
    readonly property string time: Clock.now.toLocaleString(Clock.locale, Clock.twelveHour ? "h:mm" : "HH:mm")
    // "Domingo, 20 de diciembre"
    readonly property string date: Clock.capitalize(
        Clock.now.toLocaleDateString(Clock.locale, "dddd, d 'de' MMMM"))

    // Debajo del campo.
    readonly property string hint: {
        if (root.problem !== "")
            return root.problem;
        if (root.failures > 0 && root.buffer === "" && !root.checking)
            return "Contraseña incorrecta.";
        return "";
    }

    readonly property bool canType: !root.checking && !root.unlocking

    signal failed()

    function lock(): void {
        if (root.locked)
            return;
        root.reset();
        LockRepository.lock();
    }

    // Lo llama modules/lock al arrancar la shell.
    function restore(): void {
        LockRepository.restore();
    }

    function submit(): void {
        if (root.buffer === "" || !root.canType)
            return;
        root.problem = "";
        LockRepository.authenticate(root.buffer);
    }

    function clear(): void {
        if (root.canType)
            root.buffer = "";
    }

    function reset(): void {
        root.buffer = "";
        root.failures = 0;
        root.problem = "";
        root.unlocking = false;
    }

    Connections {
        target: LockRepository

        function onSucceeded() {
            root.buffer = "";
            root.unlocking = true;
            leave.restart();
        }

        function onFailed() {
            root.buffer = "";
            root.failures += 1;
            root.failed();
        }

        function onErrored(message) {
            root.problem = message;
            root.failed();
        }
    }

    // Lo que dura la animación de salida (LockContent).
    Timer {
        id: leave

        interval: 450
        onTriggered: {
            LockRepository.unlock();
            root.reset();
        }
    }
}
