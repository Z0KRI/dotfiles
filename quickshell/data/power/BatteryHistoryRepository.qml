pragma Singleton

// REPOSITORIO: el historial de la batería que lleva tu shell, para las
// gráficas de Ajustes › Batería ("Nivel de batería" y "Uso con la pantalla
// encendida"). Linux no guarda cuánto tiempo estuvo prendida la pantalla, así
// que lo anota la shell: cada minuto, el nivel, si está en el cargador y si
// alguna pantalla estaba encendida.
//
// Se guarda por TRAMOS de 15 minutos (no por minuto): 10 días son 960
// tramos, un JSON chico. Cada tramo: { t (inicio, unix), level (0-100, el
// último), charging (alguna vez en el tramo), screen (segundos con pantalla) }.
// Lo de más de 10 días se borra.
//
// Solo guarda: qué es un tramo, cuándo se anota y qué se enseña es de
// domain/power/BatteryHealth.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int slotSeconds: 15 * 60
    readonly property int keepSeconds: 10 * 24 * 3600

    readonly property var slots: store.slots

    // ¿Hay alguna pantalla encendida? Lo pregunta checkScreen() a Hyprland
    // (`dpmsStatus`): con la pantalla apagada por inactividad sigue habiendo
    // sesión, pero no cuenta como uso.
    property bool screenOn: true

    function checkScreen(): void {
        if (!screenProbe.running)
            screenProbe.running = true;
    }

    // Anota una lectura en el tramo de `t`. `seconds`: cuánto tiempo cubre
    // (lo que pasó desde la lectura anterior).
    function record(t: real, level: real, charging: bool, seconds: real): void {
        const start = Math.floor(t / root.slotSeconds) * root.slotSeconds;
        const list = store.slots.filter(slot => slot.t >= t - root.keepSeconds);
        const last = list.length > 0 ? list[list.length - 1] : null;

        if (last && last.t === start) {
            list[list.length - 1] = {
                t: start,
                level: level,
                charging: last.charging || charging,
                screen: Math.min(root.slotSeconds, last.screen + (root.screenOn ? seconds : 0))
            };
        } else {
            list.push({ t: start, level: level, charging: charging, screen: root.screenOn ? seconds : 0 });
        }

        store.slots = list;
    }

    Process {
        id: screenProbe

        command: ["hyprctl", "-j", "monitors"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const monitors = JSON.parse(this.text);
                    root.screenOn = monitors.length === 0 || monitors.some(m => m.dpmsStatus !== false);
                } catch (error) {
                    root.screenOn = true;
                }
            }
        }
    }

    FileView {
        path: Quickshell.statePath("battery-history.json")
        watchChanges: false

        onAdapterUpdated: writeAdapter()

        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: store

            property var slots: []
        }
    }
}
