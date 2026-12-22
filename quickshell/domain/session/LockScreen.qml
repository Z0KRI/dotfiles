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
//   - Antes de dormirse (cerrar la tapa, Suspender, el botón de encendido)
//     se bloquea, y la computadora espera a que la pantalla ya esté tapada
//     para suspender: al abrir la tapa no se ve el escritorio ni un instante.
//     Si en 3 s no quedó tapada, se deja dormir igual (no se traba).
//   - `loginctl lock-session` también bloquea.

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

    // Hyprland confirmó que todos los monitores ya están tapados. Lo informa
    // modules/lock (es el WlSessionLock el que lo sabe).
    property bool secure: false

    // La computadora está esperando a que bloqueemos para dormirse.
    property bool sleepPending: false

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

    // También desde modules/lock: empezar a escuchar a logind (dormir y
    // lock-session).
    function watchSleep(): void {
        SleepRepository.start();
    }

    onSecureChanged: root.letSleep()

    // Si la computadora espera y la pantalla ya está tapada, ya puede dormir.
    function letSleep(): void {
        if (!root.sleepPending || !root.secure)
            return;
        root.sleepPending = false;
        sleepTimeout.stop();
        SleepRepository.release();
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

    Connections {
        target: SleepRepository

        function onPreparingForSleep() {
            root.sleepPending = true;
            // Justo estaba desbloqueando (la animación de salida): se queda
            // bloqueada, o al despertar se desbloquearía sola.
            if (root.unlocking) {
                leave.stop();
                root.unlocking = false;
            }
            root.lock();
            sleepTimeout.restart();
            root.letSleep();
        }

        function onResumed() {
            root.sleepPending = false;
            sleepTimeout.stop();
        }

        function onLockRequested() {
            root.lock();
        }
    }

    // Por si Hyprland nunca confirma el bloqueo: mejor dormir que quedarse
    // con la laptop despierta en la mochila. (logind igual deja de esperar a
    // los 5 s.)
    Timer {
        id: sleepTimeout

        interval: 3000
        onTriggered: {
            console.warn("[lock] la pantalla no quedó bloqueada a tiempo; se deja dormir igual.");
            root.sleepPending = false;
            SleepRepository.release();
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
