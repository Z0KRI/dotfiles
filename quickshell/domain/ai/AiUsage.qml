pragma Singleton

// DOMINIO: el uso de tus CLI de IA, listo para dibujar (modules/usage).
//
// Reglas:
//   - Solo salen los CLI instalados y con sesión (eso lo filtra el script) y
//     de los que se pudo leer al menos un límite.
//   - El anillo de cada CLI enseña su límite MÁS LLENO: es el que te va a
//     frenar primero. El detalle de todos va en el globo.
//   - El color dice qué tan lleno va, no de qué CLI es: "low" hasta 50 %,
//     "mid" hasta 70 %, "high" de ahí en adelante.

import QtQuick
import Quickshell
import qs.data.ai
import qs.domain.time

Singleton {
    id: root

    readonly property bool demo: AiUsageRepository.demo

    function setDemo(on): void {
        AiUsageRepository.demo = on;
    }

    function refresh(): void {
        AiUsageRepository.refresh();
    }

    function levelOf(percent): string {
        return percent >= 70 ? "high" : percent >= 50 ? "mid" : "low";
    }

    // Cuánto falta, corto: "51 min", "3 h", "2 d". "" si no se sabe.
    function remaining(resetsAt, nowMs): string {
        if (!resetsAt)
            return "";
        const minutes = Math.round((resetsAt * 1000 - nowMs) / 60000);
        if (minutes <= 0)
            return "ya";
        if (minutes < 60)
            return minutes + " min";
        if (minutes < 48 * 60)
            return Math.round(minutes / 60) + " h";
        return Math.round(minutes / 1440) + " d";
    }

    // Lo mismo, en frase: "Reinicia en 51 min", "Reinicia jue 12:00 a. m.".
    function resetText(resetsAt, nowMs): string {
        if (!resetsAt)
            return "";
        const minutes = Math.round((resetsAt * 1000 - nowMs) / 60000);
        if (minutes <= 0)
            return "Se reinicia ya";
        if (minutes < 24 * 60)
            return "Reinicia en " + root.remaining(resetsAt, nowMs);
        return "Reinicia " + new Date(resetsAt * 1000).toLocaleString(
            Clock.locale, Clock.twelveHour ? "ddd h:mm ap" : "ddd HH:mm");
    }

    // [{ id, name, mark, percent, level, remaining,
    //    rows: [{ label, percent, level, usedText, resetText }] }]
    readonly property var clis: {
        const nowMs = Clock.now.getTime();
        const out = [];
        for (const cli of AiUsageRepository.clis) {
            const limits = (cli.limits ?? []).filter(l => typeof l.percent === "number");
            if (limits.length === 0)
                continue;

            const rows = limits.map(l => {
                const percent = Math.max(0, Math.min(100, Math.round(l.percent)));
                return {
                    label: String(l.label ?? ""),
                    percent: percent,
                    level: root.levelOf(percent),
                    usedText: percent + " % usado",
                    resetText: root.resetText(l.resetsAt, nowMs),
                    remaining: root.remaining(l.resetsAt, nowMs)
                };
            });

            let fullest = rows[0];
            for (const row of rows)
                if (row.percent > fullest.percent)
                    fullest = row;

            out.push({
                id: String(cli.id),
                name: String(cli.name ?? cli.id),
                mark: String(cli.mark ?? "?"),
                percent: fullest.percent,
                level: fullest.level,
                remaining: fullest.remaining,
                rows: rows
            });
        }
        return out;
    }
}
