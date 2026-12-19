pragma Singleton

// CASO DE USO: "Apps que usan mucha energía", en el menú de la batería.
// Reglas:
//   - Solo se mide mientras alguien lo mira (el menú abierto), cada 3
//     segundos. Con un contador, como la búsqueda de Wi-Fi.
//   - Varios procesos con el mismo nombre son la misma app (Firefox abre
//     uno por pestaña): se suman.
//   - "Mucha" es más de 25 % de un núcleo, sostenido en la medición. Lo de
//     menos es ruido de fondo.
//   - El nombre es el de su app si tiene una (el .desktop), si no el del
//     comando, con mayúscula. top y la propia shell no cuentan: medirlos
//     los haría aparecer siempre.
//   - Hasta 5, de la que más gasta a la que menos.

import QtQuick
import Quickshell
import qs.data.applications
import qs.data.power

Singleton {
    id: root

    readonly property real threshold: 25

    // Los que no cuentan: el propio medidor y la shell.
    readonly property var ignored: ["top", "awk", "sh", "qs", "quickshell"]

    readonly property bool loaded: EnergyUsageRepository.loaded

    readonly property var apps: {
        const totals = {};
        for (const process of EnergyUsageRepository.processes) {
            const command = process.command.split(" ")[0].split("/").pop();
            if (command === "" || root.ignored.indexOf(command) >= 0)
                continue;
            totals[command] = (totals[command] ?? 0) + process.cpu;
        }

        return Object.keys(totals)
            .filter(command => totals[command] >= root.threshold)
            .sort((a, b) => totals[b] - totals[a])
            .slice(0, 5)
            .map(command => ({ command: command, name: root.nameOf(command), cpu: Math.round(totals[command]) }));
    }

    function nameOf(command: string): string {
        const app = AppRepository.nameFor(command);
        if (app !== "")
            return app;
        return command.charAt(0).toUpperCase() + command.slice(1);
    }

    property int watchers: 0

    function startWatching(): void {
        root.watchers++;
        EnergyUsageRepository.sample();
    }

    function stopWatching(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.watchers > 0
        onTriggered: EnergyUsageRepository.sample()
    }
}
