pragma Singleton

// CASO DE USO: el impulso al interactuar. Cuando tocas la shell (un atajo,
// la barra, un cajón, el buscador), el equipo sube la potencia un instante y
// la devuelve solo. Es lo que hacen los teléfonos al tocar la pantalla.
//
// Por qué: en "Automático" (balanced) el procesador descansa entre tareas y
// tarda en despertar. Una shell es justo eso, trabajos cortos y de golpe, y
// los pilla dormido: medido en una MacBook de 12" (con el turbo encendido), el
// buscador tardaba 170 ms en pintar su primer cuadro; pidiendo la potencia al
// pulsar, 105 ms; y pidiéndola 100 ms antes (al tocar ⌘, antes de que llegue
// el Espacio), 60 ms. Con "Alto rendimiento" fijo son 47 ms, pero ese modo
// calienta un equipo sin ventilador (81 °C en 40 s de uso); el impulso, no
// (40-42 °C en la misma prueba).
//
// Reglas:
//   - Solo en un equipo con batería y con el modo "performance" de
//     power-profiles-daemon. En el escritorio, o con TLP, no existe: no se
//     compila ni se arranca nada.
//   - Solo sobre "Automático". En bajo consumo no se pide nada (tú pediste
//     ahorrar) y en alto rendimiento no hace falta.
//   - No se cambia el perfil: se RETIENE "performance" un momento
//     (data/power/BoostRepository) y se suelta. Tu elección no se toca.
//   - Cada motivo dura lo que necesita (`rules`): avisar que viene algo,
//     abrir, cerrar, o un paso corto (una tecla en el buscador, una página
//     de Ajustes). Pedir otra vez mientras dura solo alarga el plazo.
//   - Presupuesto: un cubo de milisegundos (5 s) que se rellena despacio.
//     En un rato de uso seguido, el equipo pasa acelerado esos 5 s de
//     reserva más un 15 % del tiempo: 14 s del primer minuto como mucho, y
//     a la larga el 15 %. Lo último del cubo se guarda para abrir y cerrar:
//     lo que se anticipa o se teclea no puede gastárselo.
//   - Tope: 3 s retenidos por tanda y luego 1 s de descanso (lo impone el
//     ayudante, pida lo que pida esto).
//   - Guardas: no arranca con el procesador a 70 °C o más (y si ya iba, se
//     corta a 80 °C), con la batería en 20 % o menos sin cargador, con la
//     pantalla bloqueada, ni al ir a dormir.
//   - Nunca falla hacia afuera: `request()` devuelve false y ya. Un cajón no
//     puede dejar de abrir porque el impulso tenga un problema.
//
// Quién lo pide:
//   - Este archivo, mirando a los que ya saben qué se abre: el borde de
//     abajo (BottomEdge: Spotlight, portapapeles, Mission Control, chuleta y
//     fondos), Ajustes y las notificaciones. No se les tocó una línea.
//   - Los módulos, para lo que solo ellos ven: ⌘ al presionarse
//     (modules/keys/BoostKeys), el cursor sobre la barra y sus cajones
//     (modules/bar/BarFrame), la isla al pasar el ratón y el buscador al
//     escribir.
//
// Para verlo trabajar:  qs ipc call boost dump

import QtQuick
import Quickshell
import qs.core.theme
import qs.data.power
import qs.data.session
import qs.data.system
import qs.domain.desktop
import qs.domain.notifications
import qs.domain.settings

Singleton {
    id: root

    // ── Dónde existe ──────────────────────────────────────────
    readonly property bool supported: Battery.present

    readonly property bool enabled: PreferencesRepository.interactionBoost

    function setEnabled(on: bool): void {
        PreferencesRepository.interactionBoost = on;
        if (!on)
            root.stop();
    }

    // Qué le falta a este equipo para poder: "" (nada), "battery" (no es un
    // portátil), "daemon" (sin power-profiles-daemon), "profile" (no tiene
    // alto rendimiento), "compiler", "sensor" o "crash" (ver BoostRepository).
    readonly property string missing: {
        if (!root.supported)
            return "battery";
        if (BatteryInfoRepository.loaded && BatteryInfoRepository.profiles.indexOf("performance") < 0)
            return BatteryInfoRepository.profile === "" ? "daemon" : "profile";
        return BoostRepository.unavailable;
    }

    readonly property bool available: root.missing === ""

    // Encendido y posible en este equipo. Lo miran los que anticipan (la
    // barra, la isla), para no armar un temporizador en balde.
    readonly property bool live: root.enabled && root.available

    // ¿Está acelerado ahora mismo?
    readonly property bool active: BoostRepository.held

    // El ayudante solo vive si el impulso está encendido y el equipo tiene de
    // dónde pedir: batería y el modo "performance". Eso último se sabe con la
    // primera lectura de BatteryInfoRepository (que blocker() también
    // espera); antes de ella no se compila ni se arranca nada.
    Binding {
        target: BoostRepository
        property: "wanted"
        value: root.supported && root.enabled && BatteryInfoRepository.loaded
               && BatteryInfoRepository.profiles.indexOf("performance") >= 0
    }

    // ── La política ───────────────────────────────────────────
    //
    //   ms     cuánto dura desde que se pide.
    //   start  lo que se cobra por ARRANCAR una retención, además de lo que
    //          dure (son dos llamadas al demonio, una de ellas con consulta a
    //          polkit, y otra más al soltar). Solo lo paga anticipar: es una
    //          apuesta, y con el cubo vacío no se puede apostar más de 12 a
    //          15 veces por minuto. Abrir, cerrar y teclear van a tu ritmo, y
    //          los frena el cubo, no esta cuota.
    //   spare  si puede gastar la reserva del cubo.
    //
    // Abrir y cerrar salen de las animaciones del marco (Theme.frame): si
    // algún día las cambias, el impulso las sigue. A la de abrir se le suma
    // lo que tarda en salir el primer cuadro.
    readonly property var rules: ({
        warm: { ms: 300, start: 450, spare: false },
        open: { ms: Theme.frame.openDuration + 160, start: 0, spare: true },
        close: { ms: Theme.frame.closeDuration + 70, start: 0, spare: true },
        type: { ms: 300, start: 0, spare: false }
    })

    readonly property int capacity: 5000     // ms que caben en el cubo
    readonly property real refill: 0.15      // ms de crédito por cada ms de reloj
    readonly property int reserve: 1500      // lo que se guarda para abrir y cerrar
    readonly property int minimum: 150       // menos que esto no vale la pena arrancar
    readonly property int maxTemp: 70        // °C
    readonly property int lowBattery: 20     // %, el del primer aviso de batería baja
    readonly property int hotPause: 5000     // ms sin volver a preguntar tras un "caliente"

    property real credit: root.capacity
    property real creditAt: Date.now()
    property real until: 0          // hasta cuándo está pedido
    property real startPaid: 0      // el arranque cobrado y todavía sin confirmar
    property real hotUntil: 0
    property real restUntil: 0
    property real warmedAt: 0       // el último aviso, para saber si acertó
    property bool warmPending: false   // se pidió arrancar por un aviso, y falta que conteste

    // Por qué no se daría un impulso ahora ("" = sí se daría).
    function blocker(): string {
        if (!root.enabled)
            return "off";
        if (root.missing !== "")
            return root.missing;
        if (!BoostRepository.ready)
            return "starting";
        if (!BatteryInfoRepository.loaded)
            return "unknown";

        const profile = BatteryInfoRepository.profile;
        if (profile !== "balanced") {
            root.recheck();
            return profile === "power-saver" ? "saver" : profile === "performance" ? "performance" : "unknown";
        }

        if (LockRepository.locked)
            return "locked";
        if (!Battery.plugged && Battery.percent >= 0 && Battery.percent <= root.lowBattery)
            return "battery-low";

        const now = Date.now();
        if (now < root.hotUntil)
            return "hot";
        if (now < root.restUntil)
            return "rest";
        return "";
    }

    // Pedir un impulso. `reason`: "warm", "open", "close" o "type".
    // Devuelve si se dio. Nunca lanza un error.
    function request(reason: string): bool {
        if (!root.enabled)
            return false;

        try {
            return root.grant(reason);
        } catch (error) {
            console.warn("impulso:", error);
            return false;
        }
    }

    function grant(reason: string): bool {
        const rule = root.rules[reason];
        if (!rule)
            return false;

        root.count("requests", reason);

        const why = root.blocker();
        if (why !== "")
            return root.refuse(why);

        const now = Date.now();
        root.credit = Math.min(root.capacity, root.credit + (now - root.creditAt) * root.refill);
        root.creditAt = now;

        // ¿Hay que arrancar una retención, o basta con alargar la que hay?
        const starting = !BoostRepository.held && now >= root.until;
        const from = Math.max(root.until, now);
        const wanted = Math.max(0, now + rule.ms - from);

        // Ya está cubierto por algo que se pidió antes.
        if (wanted === 0) {
            root.hit(reason, now);
            root.count("granted", reason);
            return true;
        }

        const start = starting ? rule.start : 0;
        const room = root.credit - start - (rule.spare ? 0 : root.reserve);
        const add = Math.min(wanted, room);

        if (add < (starting ? root.minimum : 1))
            return root.refuse("budget");

        if (!BoostRepository.hold(from + add - now, root.maxTemp))
            return root.refuse("paused");

        root.credit -= start + add;
        root.until = from + add;

        if (starting) {
            root.startPaid = start;
            root.warmPending = reason === "warm";
            if (root.warmPending)
                root.warmedAt = now;
        }

        root.hit(reason, now);
        root.count("granted", reason);
        return true;
    }

    // La shell solo relee el modo de energía cuando abres su menú o Ajustes.
    // Si lo cambiaste por fuera (una terminal) y volviste a "Automático", el
    // impulso se quedaría apagado sin saberlo. Así que, mientras esté
    // bloqueado por el modo, de vez en cuando se le pregunta al demonio
    // (una lectura barata); si no coincide, BatteryInfoRepository relee.
    property real recheckedAt: 0

    function recheck(): void {
        const now = Date.now();
        if (now - root.recheckedAt < 30000)
            return;
        root.recheckedAt = now;
        BoostRepository.ask();
    }

    // Soltar ya (al apagarlo, al ir a dormir).
    function stop(): void {
        BoostRepository.release();
    }

    // Rearmar el ayudante si se rindió.
    function retry(): void {
        BoostRepository.retry();
    }

    // ── Lo que contesta el ayudante ───────────────────────────
    Connections {
        target: BoostRepository

        function onAcquired(ms, lag) {
            root.startPaid = 0;
            root.stats.starts++;
            if (root.warmPending)
                root.stats.warms++;
            root.warmPending = false;
        }

        function onDropped(why, heldMs) {
            const now = Date.now();
            root.stats.heldMs += heldMs;
            root.stats.drops[why] = (root.stats.drops[why] || 0) + 1;

            if (why === "cap")
                root.restUntil = now + 1000;
            else if (why === "hot")
                root.hotUntil = now + root.hotPause;

            // Lo pedido y no usado vuelve al cubo. Menos cuando venció el
            // plazo: ahí nunca sobra nada (el plazo del ayudante va unos ms
            // por detrás del de aquí). Si `until` sigue en el futuro es que
            // este aviso se cruzó con una orden nueva, que el ayudante cumple
            // con otra retención: devolverla sería regalarla.
            if (why !== "deadline" && root.until > now) {
                root.credit = Math.min(root.capacity, root.credit + (root.until - now));
                root.until = now;
            }
        }

        function onDenied(why, active) {
            const now = Date.now();
            root.stats.denied[why] = (root.stats.denied[why] || 0) + 1;

            if (why === "hot")
                root.hotUntil = now + root.hotPause;
            else if (why === "rest")
                root.restUntil = now + 1000;

            // No se retuvo: se devuelve todo lo cobrado. Y un aviso que no
            // arrancó no cuenta, ni como aviso ni como acierto.
            root.credit = Math.min(root.capacity, root.credit + root.startPaid + Math.max(0, root.until - now));
            root.startPaid = 0;
            root.until = now;
            if (root.warmPending) {
                root.warmPending = false;
                root.warmedAt = 0;
            }
        }
    }

    // ── Quién lo pide, sin tocarlos ───────────────────────────
    //
    // Se miran las propiedades de los que ya deciden qué se abre, en vez de
    // meter una llamada dentro de cada uno: así nada de aquí puede romper una
    // apertura, y quitar el impulso es borrar este archivo.

    // El borde de abajo: Spotlight, portapapeles, Mission Control, chuleta y
    // fondos. Pasar de uno a otro también es abrir.
    Connections {
        target: BottomEdge

        function onOwnerChanged() {
            root.request(BottomEdge.owner !== "" ? "open" : "close");
        }
    }

    Connections {
        target: SettingsControl

        function onShownChanged() {
            root.request(SettingsControl.shown ? "open" : "close");
        }

        // Cambiar de página con Ajustes abierto: un paso corto.
        function onSectionChanged() {
            if (SettingsControl.shown)
                root.request("type");
        }
    }

    Connections {
        target: NotificationCenter

        function onOpenChanged() {
            root.request(NotificationCenter.open ? "open" : "close");
        }
    }

    // Al ir a dormir no se deja nada retenido. (El ayudante tiene su propio
    // plazo y lo cumple al despertar; esto es por no dormirse acelerado.)
    Connections {
        target: SleepRepository

        function onPreparingForSleep() {
            root.stop();
        }
    }

    // ── La cuenta, para el diagnóstico ────────────────────────
    //
    // Solo números, y solo de esta sesión de la shell (no se guardan): con
    // ellos se ve qué se pide de más y qué se queda corto.
    property var stats: root.fresh()

    function fresh(): var {
        return {
            since: Date.now(),
            requests: {},     // por motivo
            granted: {},      // por motivo
            refused: {},      // por causa, antes de pedírselo al ayudante
            denied: {},       // por causa, las que negó el ayudante
            drops: {},        // por qué terminó cada retención
            starts: 0,        // retenciones que el demonio concedió (tres llamadas cada una)
            warms: 0,         // de esas, cuántas fueron por anticipar
            warmHits: 0,      // y cuántas acertaron (después vino un abrir)
            heldMs: 0
        };
    }

    function count(kind: string, key: string): void {
        root.stats[kind][key] = (root.stats[kind][key] || 0) + 1;
    }

    function refuse(why: string): bool {
        root.count("refused", why);
        return false;
    }

    // ¿Lo que se anticipó sirvió? Si tras un aviso llega algo de verdad.
    function hit(reason: string, now: real): void {
        if (reason === "warm" || root.warmedAt === 0)
            return;
        if (now - root.warmedAt <= 1000)
            root.stats.warmHits++;
        root.warmedAt = 0;
    }

    // qs ipc call boost dump
    function dump(): var {
        const now = Date.now();
        const seconds = Math.max(1, (now - root.stats.since) / 1000);

        return {
            enabled: root.enabled,
            supported: root.supported,
            missing: root.missing,
            blocker: root.blocker(),
            active: root.active,
            creditMs: Math.round(Math.min(root.capacity, root.credit + (now - root.creditAt) * root.refill)),
            capacityMs: root.capacity,
            profile: BatteryInfoRepository.profile,
            plugged: Battery.plugged,
            batteryPercent: Battery.percent,
            temp: BoostRepository.temp,
            turbo: BoostRepository.turbo,
            helper: { ready: BoostRepository.ready, unavailable: BoostRepository.unavailable },
            rules: root.rules,
            stats: root.stats,
            heldPercent: Math.round(root.stats.heldMs / seconds / 10 * 10) / 10,
            startsPerMinute: Math.round(root.stats.starts / seconds * 600) / 10,
            // Las últimas retenciones: lo que tardó el demonio (ms) y lo que
            // tardó la orden en llegarle al ayudante (lag).
            latencies: BoostRepository.latencies
        };
    }
}
