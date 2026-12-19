pragma Singleton

import Quickshell

Singleton {
    id: root

    readonly property string userName: Quickshell.env("USER") ?? ""

    // La foto de la cuenta: ~/.face, donde la dejan GDM y los demás gestores.
    readonly property string userPicture: "file://" + Quickshell.env("HOME") + "/.face"

    function lock(): void {
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function suspend(): void {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function reboot(): void {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function powerOff(): void {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    // Termina la sesión actual. Funciona igual con cualquier compositor.
    function logout(): void {
        Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""]);
    }

    // pkill qs; qs -d, como update.sh: espera a que la vieja se cierre y,
    // si `section` no está vacío, vuelve a abrir Ajustes en esa sección. Va
    // suelto (execDetached): sobrevive a la shell que lo lanzó.
    function restartShell(section): void {
        const reopen = /^[a-z]+$/.test(section ?? "") ? section : "";
        Quickshell.execDetached(["sh", "-c", [
            "sleep 0.2",
            "pkill -x qs; pkill -x quickshell",
            "for i in $(seq 50); do pgrep -x qs >/dev/null || pgrep -x quickshell >/dev/null || break; sleep 0.1; done",
            "pkill -9 -x qs; pkill -9 -x quickshell",
            "qs -d >/dev/null 2>&1 || exit 1",
            "[ -n \"$1\" ] || exit 0",
            "for i in $(seq 30); do sleep 0.2; qs ipc call settings go \"$1\" >/dev/null 2>&1 && exit 0; done"
        ].join("\n"), "sh", reopen]);
    }

    // Modo "matar ventana" de Hyprland: la ventana que clickees se cierra a la fuerza.
    function forceQuit(): void {
        Quickshell.execDetached(["hyprctl", "kill"]);
    }
}