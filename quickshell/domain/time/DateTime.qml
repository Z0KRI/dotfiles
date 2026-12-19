// CASO DE USO: Ajustes › General › Fecha y hora, como en macOS.
// Reglas:
//   - "Ajustar fecha y hora automáticamente" es NTP (systemd-timesyncd). Con
//     él encendido no se puede poner la hora a mano: "Establecer…" solo sale
//     con él apagado (macOS igual).
//   - La zona horaria se elige buscando una ciudad; la lista dice el país,
//     el nombre de la zona y la diferencia con UTC.
//   - "Zona horaria automática" usa tu ubicación aproximada por IP: al
//     encenderla, al arrancar la shell y cada 2 horas. Si cambia, se aplica
//     sola (install.sh deja hacerlo sin contraseña).
//   - "Hora de 24 horas" es la misma preferencia que la de la barra.
//   - Tras cambiar la zona, la barra sigue con la vieja hasta reiniciar la
//     shell (los programas leen la zona al arrancar); se ofrece el botón.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.time
import qs.data.system
import qs.data.session

Singleton {
    id: root

    readonly property bool loaded: TimeDateRepository.loaded
    readonly property bool automatic: TimeDateRepository.ntp
    readonly property bool canAutomatic: TimeDateRepository.canNtp
    readonly property bool synced: TimeDateRepository.synced
    readonly property string server: TimeDateRepository.server
    readonly property bool applying: TimeDateRepository.applying
    readonly property string lastError: TimeDateRepository.lastError

    readonly property string zone: TimeDateRepository.timezone
    readonly property var zoneNames: TimeDateRepository.names[root.zone] ?? null

    // "Ciudad de México"
    readonly property string city: root.cityOf(root.zone)
    // "Hora central (México)"
    readonly property string zoneLabel: root.zoneNames
        ? root.zoneNames[2] + (root.zoneNames[1] !== "" ? " (" + root.zoneNames[1] + ")" : "")
        : root.zone
    // "UTC−6 · CST"
    readonly property string offsetLabel: {
        const offset = root.utc(TimeDateRepository.offset);
        const abbreviation = TimeDateRepository.abbreviation;
        return /^[A-Z]{2,5}$/.test(abbreviation) ? offset + " · " + abbreviation : offset;
    }

    // La zona con la que arrancó la shell: si ya no es esa, la barra miente
    // hasta reiniciar.
    property string startZone: ""
    readonly property bool needsRestart: root.startZone !== "" && root.zone !== "" && root.zone !== root.startZone

    readonly property bool twelveHour: Clock.twelveHour
    readonly property bool autoZone: PreferencesRepository.timezoneAuto

    // Las hojas.
    property bool pickingZone: false
    property bool settingTime: false

    // ── La lista de zonas (hoja) ─────────────────────────────
    readonly property bool zonesLoading: TimeDateRepository.zonesLoading
    readonly property var zones: TimeDateRepository.zones.map(entry => {
        const names = TimeDateRepository.names[entry.zone] ?? null;
        return {
            zone: entry.zone,
            city: root.cityOf(entry.zone),
            detail: [names?.[1] ?? "", names?.[2] ?? root.region(entry.zone)].filter(part => part !== "").join(" · "),
            offset: root.utc(entry.offset),
            minutes: root.minutes(entry.offset)
        };
    })

    // Hasta 80: con lo que escribes, en cualquier orden y sin acentos.
    function searchZones(query): var {
        const words = root.fold(query).split(/\s+/).filter(word => word !== "");
        const list = words.length === 0
            ? root.zones.filter(entry => TimeDateRepository.names[entry.zone] !== undefined)
            : root.zones.filter(entry => {
                const haystack = root.fold(entry.city + " " + entry.detail + " " + entry.zone + " " + entry.offset);
                return words.every(word => haystack.indexOf(word) >= 0);
            });
        return list.slice()
                   .sort((a, b) => a.minutes - b.minutes || a.city.localeCompare(b.city, "es"))
                   .slice(0, 80);
    }

    // ── Acciones ─────────────────────────────────────────────
    function refresh(): void {
        TimeDateRepository.refresh();
    }

    function setAutomatic(on): void {
        TimeDateRepository.setNtp(on);
    }

    function openZones(): void {
        TimeDateRepository.loadZones();
        root.pickingZone = true;
    }

    function closeZones(): void {
        root.pickingZone = false;
    }

    function pickZone(zone): void {
        root.pickingZone = false;
        if (zone !== root.zone)
            TimeDateRepository.setTimezone(zone);
    }

    function openSetTime(): void {
        root.settingTime = true;
    }

    function closeSetTime(): void {
        root.settingTime = false;
    }

    function setTime(date): void {
        root.settingTime = false;
        TimeDateRepository.setTime(date);
    }

    function setTwelveHour(on): void {
        Clock.setTwelveHour(on);
    }

    function setAutoZone(on): void {
        PreferencesRepository.timezoneAuto = on;
        if (on)
            TimeDateRepository.locate();
    }

    function restartShell(): void {
        SessionRepository.restartShell("datetime");
    }

    // ── Ayudantes ────────────────────────────────────────────

    // "America/Argentina/Buenos_Aires" → "Buenos Aires" (si no está en zones.json).
    function cityOf(zone): string {
        const names = TimeDateRepository.names[zone];
        if (names)
            return names[0];
        return String(zone).split("/").pop().replace(/_/g, " ");
    }

    function region(zone): string {
        return String(zone).split("/")[0].replace(/_/g, " ");
    }

    // "-0600" → "UTC−6"; "+0530" → "UTC+5:30"; "+0000" → "UTC"
    function utc(offset): string {
        const match = /^([+-])(\d\d)(\d\d)$/.exec(offset ?? "");
        if (!match)
            return "";
        const hours = parseInt(match[2], 10);
        const minutes = match[3];
        if (hours === 0 && minutes === "00")
            return "UTC";
        return "UTC" + (match[1] === "-" ? "−" : "+") + hours + (minutes !== "00" ? ":" + minutes : "");
    }

    function minutes(offset): int {
        const match = /^([+-])(\d\d)(\d\d)$/.exec(offset ?? "");
        if (!match)
            return 0;
        const total = parseInt(match[2], 10) * 60 + parseInt(match[3], 10);
        return match[1] === "-" ? -total : total;
    }

    function fold(text): string {
        return String(text || "").toLowerCase()
            .replace(/[áàä]/g, "a").replace(/[éèë]/g, "e").replace(/[íìï]/g, "i")
            .replace(/[óòö]/g, "o").replace(/[úùü]/g, "u").replace(/ñ/g, "n")
            .replace(/_/g, " ");
    }

    // ── Zona automática ──────────────────────────────────────
    Connections {
        target: TimeDateRepository

        function onLocated(zone) {
            if (!root.autoZone || zone === root.zone)
                return;
            // Solo zonas de verdad: las de zones.json (o la lista del sistema).
            const known = TimeDateRepository.names[zone] !== undefined
                          || TimeDateRepository.zones.some(entry => entry.zone === zone);
            if (known)
                TimeDateRepository.setTimezone(zone);
        }

        function onLoadedChanged() {
            if (TimeDateRepository.loaded && root.startZone === "")
                root.startZone = TimeDateRepository.timezone;
        }
    }

    Component.onCompleted: {
        if (TimeDateRepository.loaded)
            root.startZone = TimeDateRepository.timezone;
    }

    Timer {
        running: root.autoZone
        repeat: true
        triggeredOnStart: true
        interval: 2 * 60 * 60 * 1000
        onTriggered: TimeDateRepository.locate()
    }
}
