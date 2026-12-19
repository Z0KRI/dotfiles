pragma Singleton

// Las reglas de la batería de esta computadora: cuánta queda, si está en el
// cargador, y CUÁNDO avisar.
//
// Lo que hace que esto no sea trivial es el "cuándo". El porcentaje cambia
// solo, de a poco, así que no sirve avisar "cuando esté por debajo de 20": al
// 19 % el aviso saldría una vez por cada lectura de UPower, para siempre. Hay
// que avisar en la BAJADA, una sola vez por umbral, y volver a armar los
// umbrales cuando la enchufas.
//
// Es el mismo problema que ya resuelve [[Keyboards]] con las baterías de los
// teclados, y se resuelve igual: se recuerda el umbral más bajo ya avisado y
// solo se avisa cuando se cruza uno por debajo de ese.
//
// No importa el tema a propósito: aquí vive el DATO (0.08) y la decisión (hay
// que avisar). Qué glifo le toca lo decide el ocupante con Theme.batteryIcon.

import QtQuick
import Quickshell
import qs.data.power

Singleton {
    id: root

    // ¿esta computadora tiene batería? En el escritorio, no.
    readonly property bool present: UPowerRepository.hasLaptop

    // De 0 a 1. -1 si no hay batería.
    readonly property real level: UPowerRepository.laptopLevel
    readonly property int percent: root.level >= 0 ? Math.round(root.level * 100) : -1

    // El modo de ahorro, que es lo que en iOS pinta todo de ámbar. Aquí es
    // el perfil `power-saver` de power-profiles-daemon: el mismo que cambia
    // [[BatteryHealth]] según tu regla de Ajustes. Sin ese programa no hay
    // perfil y esto es siempre falso.
    readonly property bool saving: BatteryInfoRepository.profile === "power-saver"

    readonly property bool plugged: UPowerRepository.plugged
    readonly property bool charging: UPowerRepository.laptopCharging
    readonly property bool full: UPowerRepository.laptopFull

    // Lo que queda, en palabras: "2 h 15 min". Vacío mientras UPower no lo
    // sepa — necesita unos minutos de medición para estimarlo, y recién
    // enchufada o recién encendida todavía no tiene con qué.
    readonly property real seconds: root.plugged ? UPowerRepository.laptopTimeToFull
                                                 : UPowerRepository.laptopTimeToEmpty

    readonly property string remaining: {
        if (root.seconds <= 0)
            return "";

        const minutes = Math.round(root.seconds / 60);

        if (minutes < 60)
            return minutes + " min";

        return Math.floor(minutes / 60) + " h " + (minutes % 60) + " min";
    }

    // ── los avisos ────────────────────────────────────────────────

    // De mayor a menor: el orden importa para `levelFor()`.
    readonly property var thresholds: [0.2, 0.1, 0.05]

    signal low(real threshold)
    signal chargerConnected()
    signal chargerDisconnected()

    // El umbral más bajo ya avisado en esta descarga. 1 = ninguno.
    property real _warned: 1

    // Al arrancar la shell no se avisa de nada: el estado que publica UPower en
    // los primeros segundos no es una novedad, es una foto de cómo estaba.
    property bool _armed: false

    Timer {
        interval: 3000
        running: true
        onTriggered: {
            root._warned = root.levelFor();
            root._armed = true;
        }
    }

    // El umbral más bajo que el nivel de AHORA ya cruzó. Al recorrer la lista
    // de mayor a menor y quedarse con el último que encaja, sale el más bajo.
    function levelFor(): real {
        let mark = 1;

        if (root.level < 0 || root.plugged)
            return mark;

        for (const threshold of root.thresholds) {
            if (root.level <= threshold)
                mark = threshold;
        }

        return mark;
    }

    onLevelChanged: {
        if (!root._armed || root.level < 0 || root.plugged)
            return;

        const next = root.levelFor();

        // Solo hacia abajo. Si subiera también se avisaría al cargar.
        if (next < root._warned) {
            root._warned = next;
            root.low(next);
        }
    }

    onPluggedChanged: {
        if (!root._armed)
            return;

        if (root.plugged) {
            // Enchufada: se reinicia el ciclo. Sin esto, desenchufarla al 15 %
            // y dejarla morir no avisaría nunca más, porque el 20 % ya estaría
            // marcado como visto de la descarga anterior.
            root._warned = 1;
            root.chargerConnected();
            return;
        }

        // Al desenchufar, lo que ya está por debajo cuenta como visto: si la
        // quitas del cargador al 8 % no tiene sentido soltarle de golpe el
        // aviso de 20 % y el de 10 %. El de 5 % sí llegará cuando lo cruce.
        root._warned = root.levelFor();
        root.chargerDisconnected();
    }
}