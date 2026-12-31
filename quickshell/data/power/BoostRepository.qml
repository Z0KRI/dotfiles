pragma Singleton

// REPOSITORIO: el único que habla con boost-hold (boost-hold.c, en esta
// carpeta; su cabecera explica qué hace y qué contesta, y boost-hold.sh lo
// compila la primera vez). Capa de datos: retiene un momento el perfil
// "performance" de power-profiles-daemon, lo suelta y cuenta qué pasó.
// Cuándo pedirlo, cuánto y con qué límites lo decide domain/power/Boost.
//
// Por qué retener y no cambiar el perfil: retener no toca el que elegiste,
// no escribe en disco y, si la shell se muere, el demonio lo suelta solo.
// Cambiarlo (`powerprofilesctl set`) reescribe su archivo de estado cada vez
// y, si la shell se cae a medias, el equipo se queda en alto rendimiento.
//
// El proceso solo existe si alguien lo quiere (`wanted`, que pone el
// dominio): en un equipo sin batería, o con el impulso apagado, aquí no se
// compila ni se arranca nada. Si se cae, vuelve a los pocos segundos; si se
// cae nada más arrancar varias veces seguidas, deja de intentarlo (`retry()`
// lo rearma). Y si contesta que en este equipo no se puede (no hay compilador,
// no corre el demonio, no hay sensor de temperatura), termina y no se insiste.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Lo pone domain/power/Boost. Sin esto no hay proceso.
    property bool wanted: false

    // Listo para retener. Falso mientras arranca y cuando no puede.
    property bool ready: false

    // Por qué no puede: "" (puede, o todavía arranca), "compiler", "daemon",
    // "sensor" (sin lectura de temperatura no hay guarda, así que no hay
    // impulso) o "crash" (se cayó tres veces seguidas al arrancar).
    property string unavailable: ""

    // ¿Está retenido ahora mismo?
    property bool held: false

    // La última temperatura del procesador que leyó el ayudante (°C), y si
    // el turbo estaba encendido. -1 y true mientras no haya lectura.
    property int temp: -1
    property bool turbo: true

    // Las últimas diez retenciones: { ms: lo que tardó el demonio, lag: lo
    // que tardó la orden en llegar al ayudante }. Para el diagnóstico.
    property var latencies: []

    signal acquired(real ms, real lag)
    // why: deadline, release, external, cap, hot, daemon o exit (el ayudante murió).
    signal dropped(string why, real heldMs)
    // why: hot, profile (el perfil activo no es balanced; `active` dice cuál),
    // rest, daemon o error.
    signal denied(string why, string active)
    // La respuesta a ask(): el perfil activo según el demonio, ahora mismo, y
    // si es por una retención nuestra.
    signal answered(string active, bool held)

    readonly property string script: Quickshell.shellPath("data/power/boost-hold.sh")

    // Las órdenes van por un socket y no por la entrada estándar del proceso:
    // lo que se escribe ahí no sale hasta que QML vuelve a su bucle de
    // eventos, y abrir una ventana pesada lo tiene ocupado. Con Ajustes la
    // orden llegaba medio segundo tarde (medido: hasta 576 ms), o sea,
    // cuando el trabajo ya estaba hecho. Por el socket se puede vaciar el
    // envío en el acto (flush). Si el socket no está, queda la entrada
    // estándar: más lenta, pero funciona.
    readonly property string socketPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/z0-boost.sock"

    function send(line: string): void {
        if (link.connected) {
            link.write(line);
            link.flush();
        } else if (helper.running) {
            helper.write(line);
        }
    }

    // Retener `ms` desde ahora (o alargar la retención que ya hay), si el
    // procesador está por debajo de `maxTemp` grados. Falso si no se mandó.
    function hold(ms: int, maxTemp: int): bool {
        if (!helper.running || !root.ready || Date.now() < root.pausedUntil)
            return false;

        root.send("hold " + Math.round(ms) + " " + Math.round(maxTemp * 1000) + " " + Date.now() + "\n");
        guard.interval = Math.round(ms) + 1500;
        guard.restart();
        return true;
    }

    function release(): void {
        if (helper.running && root.ready)
            root.send("release\n");
    }

    // Preguntarle al demonio qué perfil está activo (contesta `answered`).
    // Es una lectura barata; sirve para enterarse de un cambio hecho por
    // fuera (powerprofilesctl desde una terminal), que la shell no ve sola.
    function ask(): void {
        if (helper.running && root.ready)
            root.send("active\n");
    }

    // No retener nada durante `ms`: alguien va a cambiar el perfil a mano.
    property real pausedUntil: 0

    function pause(ms: int): void {
        root.pausedUntil = Math.max(root.pausedUntil, Date.now() + ms);
    }

    // Soltar y, cuando el ayudante lo confirme, llamar a `done`. Si no
    // contesta en 300 ms (o no está), se llama igual: quien espera no puede
    // quedarse colgado. Es para cambiar el perfil a mano: mientras hay una
    // retención, el demonio ignora que elijas "performance" (lo toma por lo
    // que ya hay) y al soltarla volvería a balanced.
    property var afterRelease: null

    function releaseThen(done: var): void {
        if (!helper.running || !root.ready) {
            done();
            return;
        }

        // Si ya había uno esperando, se cumple ahora: no se pierde ninguno.
        root.settle();
        root.afterRelease = done;
        root.send("release\n");
        acknowledge.restart();
    }

    function settle(): void {
        const done = root.afterRelease;
        root.afterRelease = null;
        acknowledge.stop();
        if (done)
            done();
    }

    // Volver a intentarlo después de que se rindió (qs ipc call boost retry).
    function retry(): void {
        root.quickFailures = 0;
        root.unavailable = "";
        if (root.wanted && !helper.running)
            helper.running = true;
    }

    onWantedChanged: {
        if (root.wanted) {
            if (root.unavailable === "")
                helper.running = true;
            return;
        }

        // Apagado: sin proceso. Al morir, el demonio suelta lo que retuviera.
        restart.stop();
        helper.running = false;
    }

    // ── El proceso ──

    property real startedAt: 0
    property int quickFailures: 0

    Process {
        id: helper

        command: ["sh", root.script, root.socketPath]
        stdinEnabled: true

        onRunningChanged: {
            if (helper.running)
                root.startedAt = Date.now();
        }

        stdout: SplitParser {
            onRead: line => {
                let message;
                try {
                    message = JSON.parse(line);
                } catch (e) {
                    return;
                }

                if (message.temp !== undefined)
                    root.temp = message.temp;

                if (message.ready) {
                    root.ready = true;
                } else if (message.unavailable) {
                    root.unavailable = message.unavailable;
                    if (message.detail)
                        console.warn("boost-hold:", message.detail);
                } else if (message.denied) {
                    // Antes que `active`: una negativa por el perfil también
                    // trae ese campo, y no es la respuesta a ask().
                    root.denied(message.denied, message.active ?? "");
                } else if (message.active !== undefined) {
                    root.answered(message.active, message.held === true);
                } else if (message.held === true) {
                    root.held = true;
                    root.turbo = message.turbo !== false;
                    root.latencies = root.latencies.concat([{ ms: message.ms, lag: message.lag }]).slice(-10);
                    root.acquired(message.ms, message.lag);
                } else if (message.held === false) {
                    root.held = false;
                    root.dropped(message.why ?? "", message.heldMs ?? 0);
                    root.settle();
                } else if (message.error) {
                    console.warn("boost-hold:", message.error);
                    root.denied("error", "");
                }
            }
        }

        // Lo que diga el compilador (boost-hold.sh) o el propio ayudante.
        stderr: SplitParser {
            onRead: line => console.warn("boost-hold:", line)
        }

        onExited: (code, status) => {
            const was = root.held;
            root.ready = false;
            root.held = false;
            if (was)
                root.dropped("exit", 0);
            root.settle();

            // Apagado a propósito, o ya dijo que aquí no se puede.
            if (!root.wanted || root.unavailable !== "")
                return;

            // Se cayó al arrancar: a la tercera, ya no se insiste.
            root.quickFailures = Date.now() - root.startedAt < 5000 ? root.quickFailures + 1 : 0;
            if (root.quickFailures < 3) {
                restart.start();
            } else {
                root.unavailable = "crash";
                console.warn("boost-hold: no arranca; no habrá impulso al interactuar (qs ipc call boost retry)");
            }
        }
    }

    // Se conecta cuando el ayudante avisa de que ya escucha.
    Socket {
        id: link

        path: root.socketPath
        connected: root.ready
    }

    Timer {
        id: restart

        interval: 3000
        onTriggered: {
            if (root.wanted && root.unavailable === "")
                helper.running = true;
        }
    }

    Timer {
        id: acknowledge

        interval: 300
        onTriggered: root.settle()
    }

    // El último seguro, del lado de la shell: el ayudante suelta solo cuando
    // vence el plazo. Si un segundo y medio después sigue diciendo que
    // retiene, algo anda mal con él: se le mata (el demonio suelta al morir
    // quien retiene) y vuelve a arrancar limpio.
    Timer {
        id: guard

        onTriggered: {
            if (!root.held)
                return;
            console.warn("boost-hold: no soltó a tiempo; se reinicia");
            helper.running = false;
        }
    }
}
