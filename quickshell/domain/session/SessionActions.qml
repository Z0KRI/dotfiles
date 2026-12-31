// CASOS DE USO: acciones sobre la sesión y el equipo.
// Casi todas solo delegan. La regla que hay es la del reposo: hay equipos
// que al suspender ya no despiertan (algunas MacBook con Linux se quedan
// colgadas y hay que apagarlas con el botón). En esos, "Reposo" bloquea y
// apaga la pantalla, y el equipo sigue encendido. Se elige en Ajustes ›
// Batería; por defecto se suspende de verdad.

pragma Singleton

import Quickshell
import qs.data.session
import qs.data.system

Singleton {
    id: root

    readonly property string userName: SessionRepository.userName

    function forceQuit(): void { SessionRepository.forceQuit(); }
    readonly property bool sleepWithoutSuspend: PreferencesRepository.sleepWithoutSuspend

    function setSleepWithoutSuspend(on: bool): void {
        PreferencesRepository.sleepWithoutSuspend = on;
    }

    function suspend(): void {
        if (!root.sleepWithoutSuspend) {
            SessionRepository.suspend();
            return;
        }

        root.lock();
        SessionRepository.screenOff();
    }
    function reboot(): void { SessionRepository.reboot(); }
    function powerOff(): void { SessionRepository.powerOff(); }
    // La pantalla de bloqueo es de la shell: se bloquea directo, sin pasar
    // por loginctl (que necesitaría a alguien escuchando).
    function lock(): void { LockScreen.lock(); }
    function logout(): void { SessionRepository.logout(); }
    function restartShell(section): void { SessionRepository.restartShell(section); }
}