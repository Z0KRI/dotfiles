// REPOSITORIO: la luz de la pantalla (el backlight de /sys/class/backlight).
//
// Solo la tienen las pantallas de portátil. En un equipo de escritorio
// `available` se queda en false y el brillo se hace por gamma.
//
// Se cambia por logind (SetBrightness), que deja hacerlo a la sesión activa
// sin ser root. Al arrancar la restaura systemd-backlight, y al despertar de
// la suspensión, el kernel.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Ya se sabe si hay luz o no. Antes de eso no conviene tocar el brillo.
    readonly property bool ready: root.found
    readonly property bool available: root.device !== "" && root.maximum > 0

    property bool found: false
    property string device: ""
    property int maximum: 0

    // level: de 0 a `maximum`.
    function setLevel(level): void {
        if (!root.available)
            return;
        Quickshell.execDetached(["busctl", "call", "--quiet", "org.freedesktop.login1",
            "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session",
            "SetBrightness", "ssu", "backlight", root.device, String(level)]);
    }

    // Un equipo puede anunciar varias. El orden es el que recomienda el
    // kernel: firmware, platform y raw; y de las raw, la de la pantalla
    // encendida (en un portátil con dos gráficas hay una por gráfica).
    // asus_screenpad es la segunda pantalla de algunos ASUS, no la principal.
    Process {
        running: true
        command: ["sh", "-c", [
            "cd /sys/class/backlight 2>/dev/null || exit 0",
            "best=; rank=9",
            "for d in *; do",
            "    [ -r \"$d/max_brightness\" ] && [ \"$d\" != asus_screenpad ] || continue",
            "    case $(cat \"$d/type\") in firmware) r=1;; platform) r=2;; *) r=4;; esac",
            "    [ $r = 4 ] && [ \"$(cat \"$d/device/enabled\" 2>/dev/null)\" = enabled ] && r=3",
            "    [ $r -lt $rank ] && { best=$d; rank=$r; }",
            "done",
            "[ -n \"$best\" ] && echo \"$best $(cat \"$best/max_brightness\")\""
        ].join("\n")]

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(" ");
                if (parts.length === 2) {
                    root.maximum = parseInt(parts[1]) || 0;
                    root.device = parts[0];
                }
                root.found = true;
            }
        }
    }
}
