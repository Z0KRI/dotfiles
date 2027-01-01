pragma Singleton

import Quickshell

Singleton {
    id: root

    readonly property string userName: Quickshell.env("USER") ?? ""

    // La foto de la cuenta: ~/.face, donde la dejan GDM y los demás gestores.
    readonly property string userPicture: "file://" + Quickshell.env("HOME") + "/.face"

    function suspend(): void {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    // Apagar la pantalla sin dormir el equipo, y con ella la luz del teclado
    // (si el equipo tiene). Espera un momento para que la pantalla de
    // bloqueo ya esté puesta. Una tecla o el ratón encienden la pantalla
    // (misc.key_press_enables_dpms, en hypr/theme/config/look_feel.lua); el
    // script se queda mirando hasta que eso pase, y entonces devuelve la luz
    // del teclado a como estaba y termina.
    //
    // La luz se cambia por logind (SetBrightness), que deja hacerlo a la
    // sesión activa sin ser root. Va suelto (execDetached): si la shell se
    // reinicia con la pantalla apagada, la luz vuelve igual.
    function screenOff(): void {
        Quickshell.execDetached(["sh", "-c", [
            "set -- /sys/class/leds/*kbd_backlight*",
            "led=${1##*/}; before=$(cat \"$1/brightness\" 2>/dev/null)",
            "light() { [ -n \"$before\" ] && busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto org.freedesktop.login1.Session SetBrightness ssu leds \"$led\" \"$1\" >/dev/null 2>&1; }",
            "sleep 1",
            "hyprctl dispatch 'hl.dsp.dpms(\"off\")' >/dev/null",
            "light 0",
            "sleep 1",
            "while hyprctl monitors -j | grep -q '\"dpmsStatus\": false'; do sleep 2; done",
            "light \"$before\""
        ].join("\n")]);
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
            // MALLOC_CONF: ver hypr/hyprland.lua, donde arranca al iniciar sesión.
            "MALLOC_CONF=thp:never qs -d >/dev/null 2>&1 || exit 1",
            "[ -n \"$1\" ] || exit 0",
            "for i in $(seq 30); do sleep 0.2; qs ipc call settings go \"$1\" >/dev/null 2>&1 && exit 0; done"
        ].join("\n"), "sh", reopen]);
    }

    // Modo "matar ventana" de Hyprland: la ventana que clickees se cierra a la fuerza.
    function forceQuit(): void {
        Quickshell.execDetached(["hyprctl", "kill"]);
    }
}