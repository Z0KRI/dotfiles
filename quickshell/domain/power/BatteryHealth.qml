pragma Singleton

// CASO DE USO: Ajustes › Batería, como el de las MacBook: salud, carga
// optimizada, modo de bajo consumo y las gráficas de las últimas 24 horas y
// los últimos 10 días.
//
// Reglas:
//   - Solo existe en una computadora con batería (Battery.present). En el
//     escritorio la sección no sale.
//   - Salud = capacidad de hoy ÷ capacidad de diseño. Como Apple: de 80 % para
//     arriba es "Normal"; abajo, "Se recomienda servicio". Si el equipo no
//     publica la de diseño, no se inventa: "No disponible".
//   - Carga optimizada = detener la carga en 80 %. Solo si el equipo deja
//     poner un límite (charge_control_end_threshold); si no, no se ofrece.
//     (La de Apple aprende tus horarios; esta es un límite fijo, que es lo
//     que Linux puede hacer en casi cualquier laptop.) Enchufada y en el
//     límite, el equipo funciona con el cargador y la batería descansa.
//   - "Cargar al 100 % esta vez" quita el límite y lo devuelve solo: al
//     desenchufar, o tras dos horas llena en el cargador (llena y quieta es
//     como más se desgasta). Solo donde el límite se cambia sin contraseña.
//   - Modo de bajo consumo: Nunca, Siempre, Solo con la batería o Solo con el
//     adaptador. Se aplica al cambiarlo y cada vez que conectas o quitas el
//     cargador, con power-profiles-daemon. Al salir de él vuelve a
//     "Equilibrado"; si tú pusiste "Rendimiento" en otro lado, no se toca.
//   - Historial: cada minuto se anota el nivel, el cargador y si había
//     pantalla encendida (BatteryHistoryRepository). Para el nivel, además,
//     el historial de UPower, que ya tiene días aunque la shell sea nueva.

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.power
import qs.data.system

Singleton {
    id: root

    readonly property bool present: Battery.present

    // ── Salud ───────────────────────────────────────────────
    readonly property var batteries: BatteryInfoRepository.batteries
    readonly property real energyFull: root.batteries.reduce((sum, b) => sum + b.energyFull, 0)
    readonly property real energyDesign: root.batteries.reduce((sum, b) => sum + b.energyDesign, 0)

    // De 0 a 1 (o -1 si no se sabe). Una batería nueva puede marcar un poco
    // más que la de diseño; se enseña como 100 %.
    readonly property real health: root.energyDesign > 0 && root.energyFull > 0
        ? Math.min(1, root.energyFull / root.energyDesign) : -1
    readonly property int healthPercent: root.health >= 0 ? Math.round(root.health * 100) : -1

    readonly property string healthStatus: {
        if (root.health < 0)
            return BatteryInfoRepository.loaded ? "No disponible" : "";
        return root.health >= 0.8 ? "Normal" : "Se recomienda servicio";
    }

    readonly property int cycles: root.batteries.reduce((most, b) => Math.max(most, b.cycles), -1)

    readonly property string model: {
        const b = root.batteries[0];
        if (!b)
            return "";
        return [b.manufacturer, b.model].filter(part => part !== "").join(" ");
    }

    readonly property string technology: ({
        "Li-ion": "Iones de litio", "Li-poly": "Polímero de litio", "NiMH": "Níquel-metal hidruro"
    })[root.batteries[0]?.technology ?? ""] ?? (root.batteries[0]?.technology ?? "")

    // ── Carga optimizada ────────────────────────────────────
    readonly property bool optimizedSupported: root.batteries.some(b => b.threshold >= 0)
    // El límite está puesto AHORA. `optimized` es lo que elegiste: sigue
    // encendido mientras cargas al 100 % "esta vez".
    readonly property bool limited: root.batteries.some(b => b.threshold > 0 && b.threshold <= 80)
    readonly property bool optimized: root.limited || root.fullOnce

    readonly property bool fullOnceSupported: root.batteries.some(b => b.silent)
    readonly property bool fullOnce: PreferencesRepository.chargeFullOnce && root.fullOnceSupported

    // Enchufada y detenida en el límite. El chip dice "llena" al llegar a él,
    // así que esto se mira antes que Battery.full.
    readonly property bool held: Battery.plugged && !Battery.charging && root.limited
                                 && Battery.percent >= 77 && Battery.percent < 99
    readonly property bool applying: BatteryInfoRepository.applying
    readonly property string error: BatteryInfoRepository.lastError

    function setOptimized(on: bool): void {
        if (root.applying || !root.optimizedSupported)
            return;
        PreferencesRepository.chargeFullOnce = false;
        BatteryInfoRepository.setThreshold(on ? 80 : 100);
    }

    function setFullOnce(on: bool): void {
        if (root.applying || !root.fullOnceSupported || !root.optimized)
            return;
        root._fullSince = 0;
        if (on)
            PreferencesRepository.chargeFullOnce = true;
        BatteryInfoRepository.setThreshold(on ? 100 : 80);
    }

    // `chargeFullOnce` se borra cuando el límite YA volvió, no al pedirlo: si
    // falla, se reintenta al minuto. Y si lo que falló fue quitarlo, también
    // se borra aquí, porque el límite sigue puesto.
    onApplyingChanged: root._settle()
    onLimitedChanged: root._settle()

    function _settle(): void {
        if (!root.applying && root.limited && PreferencesRepository.chargeFullOnce)
            PreferencesRepository.chargeFullOnce = false;
    }

    // Unix desde cuando está llena en el cargador (0 = no lo está).
    property real _fullSince: 0
    // Ya se volvió a poner el límite en esta conexión del cargador.
    property bool _restored: false

    // Cada minuto y al quitar el cargador.
    function _tendLimit(): void {
        if (root.applying || !root.infoLoaded || !root.fullOnceSupported || Battery.percent < 0)
            return;

        const now = Date.now() / 1000;
        if (!Battery.plugged)
            root._restored = false;

        if (root.fullOnce) {
            if (!Battery.plugged || Battery.percent < 99)
                root._fullSince = 0;
            else if (root._fullSince === 0)
                root._fullSince = now;

            if (!Battery.plugged || (root._fullSince > 0 && now - root._fullSince > 2 * 3600))
                root.setFullOnce(false);
            return;
        }

        // Se pasó del límite cargando: el chip lo olvidó (al restablecer el
        // SMC vuelve a 100). Se le pone otra vez, una por conexión.
        if (root.limited && Battery.charging && Battery.percent >= 85 && !root._restored) {
            root._restored = true;
            BatteryInfoRepository.setThreshold(80);
        }
    }

    // ── El estado, para el subtítulo ────────────────────────
    readonly property string statusText: {
        if (Battery.percent < 0)
            return "";
        // Enchufada, sin cargar y detenida en el límite: macOS lo llama así.
        if (root.held)
            return "Carga en espera · " + Battery.percent + " %";
        if (Battery.plugged && (Battery.full || Battery.percent >= 99))
            return "Totalmente cargada";
        if (Battery.charging)
            return "Cargando · " + Battery.percent + " %";
        return "Nivel de batería: " + Battery.percent + " %";
    }

    // ── Modo de bajo consumo ────────────────────────────────
    readonly property var lowPowerModes: [
        { value: "never", label: "Nunca" },
        { value: "always", label: "Siempre" },
        { value: "battery", label: "Solo con la batería" },
        { value: "adapter", label: "Solo con el adaptador" }
    ]

    readonly property string lowPowerMode: root.lowPowerModes.some(m => m.value === PreferencesRepository.lowPowerMode)
        ? PreferencesRepository.lowPowerMode : "never"

    // Sin power-profiles-daemon no hay con qué.
    readonly property bool lowPowerAvailable: BatteryInfoRepository.profile !== ""

    function setLowPowerMode(mode: string): void {
        if (!root.lowPowerModes.some(m => m.value === mode))
            return;
        PreferencesRepository.lowPowerMode = mode;
        root.applyLowPower();
    }

    function applyLowPower(): void {
        if (!root.lowPowerAvailable)
            return;

        const mode = root.lowPowerMode;
        const save = mode === "always"
                     || (mode === "battery" && !Battery.plugged)
                     || (mode === "adapter" && Battery.plugged);

        if (save)
            BatteryInfoRepository.setProfile("power-saver");
        else if (BatteryInfoRepository.profile === "power-saver")
            BatteryInfoRepository.setProfile("balanced");
    }

    // ── Modo de energía (el menú de la batería) ─────────────
    //
    // Como el "Modo de energía" de las MacBook Pro: Bajo consumo, Automático
    // y Alto rendimiento. Son los perfiles de power-profiles-daemon; Alto
    // rendimiento solo si este equipo lo tiene.
    readonly property var energyModes: [
        { value: "power-saver", label: "Bajo consumo", icon: Theme.systemIcons.batteryLevel.low },
        { value: "balanced", label: "Automático", icon: Theme.systemIcons.cpu },
        { value: "performance", label: "Alto rendimiento", icon: Theme.systemIcons.vrr }
    ].filter(mode => BatteryInfoRepository.profiles.indexOf(mode.value) >= 0)

    readonly property string energyMode: BatteryInfoRepository.profile

    // Ya se le preguntó al equipo (para no decir "falta" antes de saber).
    readonly property bool infoLoaded: BatteryInfoRepository.loaded

    // Elegirlo en el menú es decidir "desde ahora": Bajo consumo queda como
    // "Siempre" en Ajustes, y los otros dos lo apagan ("Nunca"). Así el
    // cargador no te lo cambia por detrás.
    function setEnergyMode(mode: string): void {
        if (mode === "power-saver") {
            root.setLowPowerMode("always");
            return;
        }
        PreferencesRepository.lowPowerMode = "never";
        BatteryInfoRepository.setProfile(mode);
    }

    // De dónde viene la energía, como lo dice macOS.
    readonly property string powerSource: Battery.plugged ? "Adaptador de corriente" : "Batería"

    // Conectar o quitar el cargador: la regla se vuelve a aplicar. Solo en
    // ese momento, para no pelear con quien cambie el modo por otro lado.
    property bool _plugged: Battery.plugged
    on_PluggedChanged: {
        root._tendLimit();
        if (root.lowPowerMode === "battery" || root.lowPowerMode === "adapter")
            root.applyLowPower();
    }

    // ── La hoja de "Salud de la batería" ────────────────────
    property bool healthShown: false

    function openHealth(): void {
        BatteryInfoRepository.refresh();
        root.healthShown = true;
    }

    function closeHealth(): void {
        root.healthShown = false;
    }

    // El "?" y "Más información…": la página de la wiki de Arch sobre la
    // batería de las laptops.
    readonly property string helpUrl: "https://wiki.archlinux.org/title/Laptop#Battery_state"

    function openHelp(): void {
        OpenerRepository.openUri(root.helpUrl);
    }

    function refresh(): void {
        root.now = Date.now() / 1000;
        BatteryInfoRepository.refresh();
    }

    // ── Historial ───────────────────────────────────────────
    //
    // Cada minuto, solo en una computadora con batería. `recording` es lo que
    // Settings.qml despierta al arrancar.
    readonly property bool recording: root.present

    property real lastSample: 0

    function sample(): void {
        const t = Date.now() / 1000;
        const seconds = root.lastSample > 0 ? Math.min(120, t - root.lastSample) : 0;
        root.lastSample = t;
        BatteryHistoryRepository.checkScreen();
        if (Battery.percent >= 0)
            BatteryHistoryRepository.record(t, Battery.percent, Battery.plugged, seconds);
        root.now = t;
        root._tendLimit();
    }

    Timer {
        interval: 60 * 1000
        repeat: true
        running: root.present
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    // Lee /sys al arrancar (para el límite y el modo) y aplica el modo de
    // bajo consumo guardado una vez que se sabe si hay power-profiles-daemon.
    Component.onCompleted: {
        if (root.present)
            BatteryInfoRepository.refresh();
    }

    // UPower puede tardar un instante en decir que hay batería: si al crearse
    // esto todavía no la había, la lectura de arriba no se hizo. Se hace en
    // cuanto aparece (sin ella no se sabe el modo de energía, y ni tu regla
    // de bajo consumo ni el impulso al interactuar pueden decidir nada).
    onPresentChanged: {
        if (root.present && !BatteryInfoRepository.loaded)
            BatteryInfoRepository.refresh();
    }

    property bool _applied: false
    readonly property bool _ready: BatteryInfoRepository.loaded
    on_ReadyChanged: {
        if (root._ready && !root._applied) {
            root._applied = true;
            if (root.lowPowerMode !== "never")
                root.applyLowPower();
        }
    }

    // ── Gráficas ────────────────────────────────────────────
    property real now: Date.now() / 1000

    readonly property int slot: BatteryHistoryRepository.slotSeconds

    // Todo lo que se sabe del nivel, del más viejo al más nuevo:
    // [{ t, level (0-100), charging }]. UPower hasta donde empieza lo de la
    // shell, y de ahí en adelante lo de la shell: si se mezclaran los dos en
    // el mismo rato, las lecturas saltarían de una fuente a otra y cada
    // salto contaría como batería gastada.
    readonly property var points: {
        const own = BatteryHistoryRepository.slots;
        const since = own.length > 0 ? own[0].t : Infinity;
        return BatteryInfoRepository.history
            .filter(p => p.t < since)
            .concat(own.map(s => ({ t: s.t, level: s.level, charging: s.charging })));
    }

    // Últimas 24 horas, en tramos de 15 minutos (96): { level (0-1, o -1 si
    // no hay dato), charging }.
    readonly property real dayStart: Math.floor(root.now / root.slot) * root.slot + root.slot - 24 * 3600

    readonly property var levels24: {
        const out = [];
        let p = 0;
        const points = root.points;
        for (let i = 0; i < 96; ++i) {
            const from = root.dayStart + i * root.slot;
            const to = from + root.slot;
            let level = -1;
            let charging = false;
            while (p < points.length && points[p].t < to) {
                if (points[p].t >= from) {
                    level = points[p].level / 100;
                    charging = charging || points[p].charging;
                }
                ++p;
            }
            out.push({ value: level, accent: charging });
        }
        return out;
    }

    // Minutos con pantalla encendida, por hora (24).
    readonly property var usage24: {
        const out = [];
        for (let h = 0; h < 24; ++h) {
            const from = root.dayStart + h * 3600;
            const seconds = BatteryHistoryRepository.slots
                .filter(s => s.t >= from && s.t < from + 3600)
                .reduce((sum, s) => sum + s.screen, 0);
            out.push(Math.min(60, Math.round(seconds / 60)));
        }
        return out;
    }

    // Últimos 10 días (con hoy): { start, used (puntos de % gastados sin
    // cargador), screen (horas con pantalla) }.
    readonly property var days10: {
        const today = new Date(root.now * 1000);
        today.setHours(0, 0, 0, 0);
        const out = [];
        for (let d = 9; d >= 0; --d) {
            const start = new Date(today.getTime() - d * 86400 * 1000);
            const from = start.getTime() / 1000;
            const to = from + 86400;
            const inDay = root.points.filter(p => p.t >= from && p.t < to);
            let used = 0;
            for (let i = 1; i < inDay.length; ++i) {
                const drop = inDay[i - 1].level - inDay[i].level;
                if (drop > 0 && !inDay[i].charging)
                    used += drop;
            }
            const screen = BatteryHistoryRepository.slots
                .filter(s => s.t >= from && s.t < to)
                .reduce((sum, s) => sum + s.screen, 0) / 3600;
            out.push({ start: from, used: Math.round(used), screen: screen });
        }
        return out;
    }

    // La última vez que llegó al 100 % (o casi), con el cargador. 0 = no en
    // estos 10 días.
    readonly property real lastFull: {
        for (let i = root.points.length - 1; i >= 0; --i) {
            if (root.points[i].level >= 99)
                return root.points[i].t;
        }
        return 0;
    }

    // Unix → "hoy, 15:04", "ayer, 15:04" o "11 dic, 15:04".
    function when(t: real): string {
        if (!(t > 0))
            return "";
        const date = new Date(t * 1000);
        const today = new Date(root.now * 1000);
        today.setHours(0, 0, 0, 0);
        const day = new Date(date);
        day.setHours(0, 0, 0, 0);
        const diff = Math.round((today - day) / 86400000);
        const time = Qt.formatTime(date, "HH:mm");
        if (diff === 0)
            return "hoy, " + time;
        if (diff === 1)
            return "ayer, " + time;
        return root.shortDate(t) + ", " + time;
    }

    readonly property var months: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]

    function shortDate(t: real): string {
        const date = new Date(t * 1000);
        return date.getDate() + " " + root.months[date.getMonth()];
    }
}
