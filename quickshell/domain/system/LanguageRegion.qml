// CASO DE USO: Ajustes › General › Idioma y región, como en macOS.
// Reglas:
//   - "Idiomas preferidos" es una lista en orden: el primero es el
//     PRINCIPAL (LANG) y los demás son a los que recurren las apps que no
//     tienen el primero (LANGUAGE). Cada idioma lleva detrás su versión sin
//     país, como hace GNOME: es_MX:es:en_US:en. LANGUAGE vive en Hyprland
//     (hosts/locale.lua): vale al abrir apps, sin contraseña ni cerrar
//     sesión. LANG y LC_* sí van al sistema (localectl).
//   - La REGIÓN decide los formatos (fecha, números, moneda, medidas,
//     papel): las LC_*. Se usa el idioma principal en ese país si existe
//     (es_US para Estados Unidos con español), y si no, otro idioma de ese
//     país. Si la región es la del idioma principal, no se pone ninguna LC_*.
//     Cambiar el orden de los idiomas no cambia la región.
//   - Un idioma que no está generado se genera solo cuando hace falta: al
//     ponerlo como principal o como región (pide tu contraseña una vez). De
//     respaldo (LANGUAGE) no hace falta generarlo: ahí solo cuentan las
//     traducciones.
//   - Las apps leen todo esto al abrirse, y la sesión al iniciar: hasta que
//     cierres sesión, la página lo avisa.
//   - El primer día de la semana es de la shell (sus calendarios): por
//     defecto, el de tu región.
//   - La shell misma sigue en español: estos ajustes son para tus apps.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.system
import qs.data.session

Singleton {
    id: root

    readonly property var names: LocaleRepository.names
    readonly property var config: LocaleRepository.effective
    readonly property bool applying: LocaleRepository.applying
    readonly property string lastError: LocaleRepository.lastError
    readonly property bool loaded: LocaleRepository.loaded

    // ["es_MX", "en_US"]: el primero es el principal.
    readonly property var preferred: {
        const list = [];
        const add = code => {
            if (code !== "" && list.indexOf(code) < 0)
                list.push(code);
        };
        add(LocaleRepository.code(root.config.LANG));
        for (const entry of String(root.config.LANGUAGE ?? "").split(":"))
            add(LocaleRepository.code(entry));
        return list.length > 0 ? list : ["es_MX"];
    }

    readonly property string primary: root.preferred[0]

    // "MX"
    readonly property string region: {
        const code = LocaleRepository.code(root.config.LC_TIME ?? "") || root.primary;
        return code.split("_")[1] ?? "";
    }
    readonly property string regionLocale: LocaleRepository.code(root.config.LC_TIME ?? "") || root.primary
    readonly property string regionName: root.regionNameOf(root.region)

    // ¿Lo de la próxima sesión es distinto de lo que ven las apps hoy?
    readonly property bool needsLogout: {
        if (!root.loaded)
            return false;
        const running = LocaleRepository.running;
        const now = LocaleRepository.code(running.LANG) || "";
        const nowTime = LocaleRepository.code(running.LC_TIME) || now;
        return now !== root.primary || nowTime !== root.regionLocale;
    }

    // Preferencias de la shell.
    readonly property int firstDayPref: PreferencesRepository.firstDayOfWeek
    // 0 = domingo … 6 = sábado
    readonly property int regionFirstDay: Qt.locale(root.regionLocale).firstDayOfWeek % 7
    readonly property int firstDayOfWeek: root.firstDayPref >= 0 ? root.firstDayPref : root.regionFirstDay

    readonly property var dayNames: ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]
    readonly property var firstDayOptions: [
        { value: -1, label: "Según la región (" + root.dayNames[root.regionFirstDay] + ")" },
        { value: 0, label: "Domingo" },
        { value: 1, label: "Lunes" },
        { value: 6, label: "Sábado" }
    ]

    // Las hojas.
    property bool addingLanguage: false
    property bool pickingRegion: false
    property bool confirmingLogout: false

    // ── Nombres ──────────────────────────────────────────────

    // "es_MX" → "Español (México)"; "es" → "Español".
    function nativeName(code): string {
        const names = root.names[code];
        if (names)
            return names[0];
        const any = Object.keys(root.names).find(key => key.split("_")[0] === code);
        return any ? root.names[any][0].replace(/\s*\(.*\)$/, "") : code;
    }

    // "en_US" → "Inglés (Estados Unidos)"
    function spanishName(code): string {
        return root.names[code]?.[1] ?? code;
    }

    function regionNameOf(country): string {
        const any = Object.keys(root.names).find(key => key.split("_")[1] === country);
        return any ? root.names[any][2] : country;
    }

    function isGenerated(code): bool {
        return LocaleRepository.generated.indexOf(code) >= 0;
    }

    // ── Listas de las hojas ──────────────────────────────────

    function fold(text): string {
        return String(text || "").toLowerCase()
            .replace(/[áàä]/g, "a").replace(/[éèë]/g, "e").replace(/[íìï]/g, "i")
            .replace(/[óòö]/g, "o").replace(/[úùü]/g, "u").replace(/ñ/g, "n");
    }

    function matches(query, text): bool {
        const words = root.fold(query).split(/\s+/).filter(word => word !== "");
        const haystack = root.fold(text);
        return words.every(word => haystack.indexOf(word) >= 0);
    }

    // Idiomas para agregar: los que no están ya. Con nada escrito, primero
    // los más comunes.
    readonly property var common: ["en_US", "es_ES", "es_US", "en_GB", "fr_FR", "pt_BR", "de_DE",
                                   "it_IT", "ja_JP", "zh_CN", "ko_KR"]

    function searchLanguages(query): var {
        const all = Object.keys(root.names).filter(code => root.preferred.indexOf(code) < 0);
        const list = String(query).trim() === ""
            ? root.common.filter(code => all.indexOf(code) >= 0)
                  .concat(all.filter(code => root.common.indexOf(code) < 0))
            : all.filter(code => root.matches(query, root.names[code][0] + " " + root.names[code][1] + " " + code));
        return list.slice(0, 120).map(code => ({
            value: code,
            title: root.names[code][0],
            detail: root.names[code][1] !== root.names[code][0] ? root.names[code][1] : "",
            trailing: root.isGenerated(code) ? "" : "No instalado"
        }));
    }

    // Regiones: un país por fila, en orden alfabético.
    readonly property var regions: {
        const seen = {};
        const list = [];
        for (const code of Object.keys(root.names)) {
            const country = code.split("_")[1];
            if (seen[country])
                continue;
            seen[country] = true;
            list.push({ value: country, title: root.names[code][2] });
        }
        return list.sort((a, b) => a.title.localeCompare(b.title, "es"));
    }

    function searchRegions(query): var {
        return root.regions
            .filter(entry => String(query).trim() === "" || root.matches(query, entry.title + " " + entry.value))
            .map(entry => ({ value: entry.value, title: entry.title, detail: root.spanishName(root.localeFor(entry.value)) }));
    }

    // El locale con el que se dan los formatos de un país: el idioma
    // principal ahí, o el de alguno de tus otros idiomas, o el primero que haya.
    function localeFor(country): string {
        for (const code of root.preferred) {
            const candidate = code.split("_")[0] + "_" + country;
            if (root.names[candidate])
                return candidate;
        }
        return Object.keys(root.names).find(key => key.split("_")[1] === country) ?? root.primary;
    }

    // ── Vista previa (como se verán en tus apps) ─────────────
    readonly property var previewLocale: Qt.locale(root.regionLocale)

    // ── Acciones ─────────────────────────────────────────────
    function refresh(): void {
        LocaleRepository.refresh();
    }

    // Arma LANG, LANGUAGE y LC_* a partir de una lista y una región.
    function write(languages, regionLocale): void {
        const language = [];
        for (const code of languages) {
            for (const entry of [code, code.split("_")[0]])
                if (language.indexOf(entry) < 0)
                    language.push(entry);
        }
        const values = {
            LANG: languages[0] + ".UTF-8",
            LANGUAGE: languages.length > 1 ? language.join(":") : ""
        };
        if (regionLocale !== languages[0]) {
            for (const key of ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"])
                values[key] = regionLocale + ".UTF-8";
        }
        LocaleRepository.apply(values);
    }

    // La región se queda aunque cambie el idioma principal, como en macOS:
    // si era la del principal viejo, pasa a ponerse con LC_*.
    function currentRegionFor(languages): string {
        return root.regionLocale;
    }

    function addLanguage(code): void {
        root.addingLanguage = false;
        if (!root.names[code] || root.preferred.indexOf(code) >= 0)
            return;
        const languages = root.preferred.concat([code]);
        root.write(languages, root.currentRegionFor(languages));
    }

    function removeLanguage(code): void {
        if (root.preferred.length < 2)
            return;
        const languages = root.preferred.filter(entry => entry !== code);
        root.write(languages, root.currentRegionFor(languages));
    }

    // Lo sube un lugar; arriba de todo = principal.
    function moveUp(code): void {
        const index = root.preferred.indexOf(code);
        if (index <= 0)
            return;
        const languages = root.preferred.slice();
        languages.splice(index, 1);
        languages.splice(index - 1, 0, code);
        root.write(languages, root.currentRegionFor(languages));
    }

    function setRegion(country): void {
        root.pickingRegion = false;
        if (country === root.region)
            return;
        root.write(root.preferred, root.localeFor(country));
    }

    function setFirstDay(value): void {
        PreferencesRepository.firstDayOfWeek = value;
    }

    function openAddLanguage(): void { root.addingLanguage = true; }
    function closeAddLanguage(): void { root.addingLanguage = false; }
    function openRegions(): void { root.pickingRegion = true; }
    function closeRegions(): void { root.pickingRegion = false; }
    function askLogout(): void { root.confirmingLogout = true; }
    function cancelLogout(): void { root.confirmingLogout = false; }

    function logout(): void {
        root.confirmingLogout = false;
        SessionRepository.logout();
    }
}
