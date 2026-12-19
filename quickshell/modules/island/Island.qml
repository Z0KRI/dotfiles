// La feature. Los ocupantes viven aquí una sola vez, el árbitro decide quién
// manda, y hay una ventana por pantalla aunque solo una la enseñe.
//
// Por IPC, la hoja de Taildrop (la usa el clic derecho de Nautilus):
//   qs ipc call taildrop send "<ruta>\n<ruta>…"   elegir a quién mandarlos
//   qs ipc call taildrop cancel                   cerrar la hoja
//   qs ipc call taildrop toggle                   recibir sí / no
//
// El árbitro vive en el módulo y no en `domain` porque necesita la lista de
// ocupantes, y los ocupantes son hijos declarados aquí. Un singleton de dominio
// que fuera a buscarlos invertiría la regla de dependencias.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core.theme
import qs.core.components.templates
import qs.domain.desktop
import qs.domain.island
import qs.domain.taildrop
import qs.modules.island.occupants

Scope {
    id: root

    // Añadir un ocupante es declararlo y sumarlo a esta lista.
    //
    // En un empate gana el primero de la lista. Taildrop va primero por la
    // hoja de dispositivos: desplegada vale 1000, igual que una notificación
    // que tengas abierta, y si arrastras archivos a la isla es la hoja la que
    // tiene que salir.
    readonly property list<QtObject> occupants: [taildrop, notification, call, battery, airpods, keyboard, phone, volume, brightness, player]

    // Las rutas llegan en un solo texto, una por línea: `qs ipc call` pasa
    // cadenas, no listas.
    IpcHandler {
        target: "taildrop"

        function send(paths: string): void {
            Taildrop.pick(paths.split("\n"));
        }
        function cancel(): void {
            Taildrop.cancel();
        }
        function toggle(): void {
            Taildrop.toggleReceiving();
        }
    }

    TaildropOccupant {
        id: taildrop
    }

    NotificationOccupant {
        id: notification
    }

    BatteryOccupant {
        id: battery
    }

    CallOccupant {
        id: call
    }

    AirPodsOccupant {
        id: airpods
    }

    KeyboardOccupant {
        id: keyboard
    }

    PhoneOccupant {
        id: phone
    }

    VolumeOccupant {
        id: volume
    }

    BrightnessOccupant {
        id: brightness
    }

    PlayerOccupant {
        id: player
    }

    // ── el árbitro ────────────────────────────────────────────────
    // Gana el de mayor prioridad entre los que quieren la island. Si nadie la
    // quiere, `null` — y ese es el caso normal, no la excepción.
    //
    // Usa `effectivePriority` y no `priority`: un ocupante desplegado se sube
    // solo por encima de todos mientras lo estés usando.
    //
    // Un ocupante apagado en Ajustes (volumen, brillo, música, AirPods,
    // teclado o iPhone) no compite: sigue vivo y sabiendo su estado, solo que no se le
    // da la isla.
    readonly property var winner: {
        let best = null;
        const list = root.occupants;
        for (let i = 0; i < list.length; ++i) {
            const candidate = list[i];
            if (!candidate.active || !IslandOccupants.allows(candidate.name))
                continue;
            if (best === null
                    || candidate.effectivePriority > best.effectivePriority)
                best = candidate;
        }
        return best;
    }

    // ── el acompañante ────────────────────────────────────────────
    //
    // El segundo en prioridad, si tiene con qué salir chico. Es la isla
    // partida de iOS: a la izquierda el que manda con su vista de siempre, a
    // la derecha una pastilla con un símbolo.
    //
    // Dos reglas, y las dos son de iOS:
    //
    //  - Con el que manda DESPLEGADO no hay acompañante. Una tarjeta abierta
    //    se queda la isla entera; nadie comparte con algo que estás mirando.
    //  - El acompañante que se despliega (al pasarle el ratón) se vuelve el
    //    que manda, y el otro pasa a acompañar. Eso no está escrito en ningún
    //    lado: sale solo de `effectivePriority`, que sube a 1000 al
    //    desplegarse. El árbitro ya lo sabía hacer.
    readonly property var partner: {
        if (root.winner === null || root.winner.isExpanded)
            return null;

        let best = null;
        const list = root.occupants;
        for (let i = 0; i < list.length; ++i) {
            const candidate = list[i];
            if (candidate === root.winner
                    || !candidate.active
                    || !candidate.compactable
                    || !IslandOccupants.allows(candidate.name))
                continue;
            if (best === null
                    || candidate.effectivePriority > best.effectivePriority)
                best = candidate;
        }
        return best;
    }

    // Los que se DIBUJAN van por detrás de los que mandan: cuando uno se va,
    // este se queda hasta que acabe la animación de salida. Sin esto la island
    // se iría vacía, porque su contenido desaparecería de golpe.
    property var drawn: null
    property var drawnPartner: null

    // Quien pierde la island no se queda desplegado a escondidas, esperando a
    // reaparecer del tamaño de una tarjeta.
    function collapseLosers(): void {
        const list = root.occupants;
        for (let i = 0; i < list.length; ++i) {
            if (list[i] !== root.winner)
                list[i].collapse();
        }
    }

    onWinnerChanged: {
        root.collapseLosers();

        if (root.winner) {
            clear.stop();
            root.drawn = root.winner;
            IslandState.occupant = root.winner.name;
            return;
        }

        IslandState.occupant = "";
        IslandState.hoveredOccupant = "";
        clear.restart();
    }

    // La pastilla de la derecha se encoge antes de irse, así que su ocupante
    // tiene que seguir vivo mientras dura ese encogimiento. Su propio reloj:
    // el acompañante va y viene sin que el que manda se mueva.
    onPartnerChanged: {
        if (root.partner) {
            clearPartner.stop();
            root.drawnPartner = root.partner;
            IslandState.partner = root.partner.name;
            return;
        }

        IslandState.partner = "";
        clearPartner.restart();
    }

    Timer {
        id: clear
        interval: Theme.island.exitDuration + 80
        onTriggered: root.drawn = null
    }

    Timer {
        id: clearPartner
        interval: Theme.island.splitDuration + 80
        onTriggered: root.drawnPartner = null
    }

    // ── las ventanas ──────────────────────────────────────────────
    //
    // Una por pantalla, pero solo existe para el compositor (mapeada, con sus
    // búferes) la que está dibujando la isla, y solo mientras dibuja algo. Sin
    // ocupante no hay ventana: la isla vacía no gasta memoria.
    //
    // Miden lo justo para la isla desplegada, con aire para el rebote de la
    // animación (OutBack se pasa un poco del tamaño final) y para lo que
    // baja desde el marco. Cada ventana con las medidas de su pantalla.

    Variants {
        model: Quickshell.screens

        IslandWindow {
            id: window

            required property var modelData
            screen: window.modelData

            // Las medidas de esta pantalla (ver Metrics.qml).
            readonly property Metrics ui: Theme.metrics(window.modelData.width)
            readonly property int frameWidth: window.ui.island.openWidth + window.ui.px(96)
            readonly property int frameHeight: window.ui.frame.thickness + window.ui.island.openHeight
                                               + window.ui.px(64)

            readonly property bool mine: IslandState.screenName === window.modelData.name

            // Cuando la isla se va a otro monitor, esta se queda lo que dura
            // la salida, para que se vea irse en vez de desaparecer de golpe.
            readonly property bool drawing: window.mine || linger.running

            onMineChanged: {
                if (!window.mine)
                    linger.restart();
            }

            Timer {
                id: linger
                interval: Theme.island.exitDuration + 80
            }

            visible: window.drawing && root.drawn !== null

            implicitWidth: window.frameWidth
            implicitHeight: window.frameHeight

            // Solo la ventana que enseña la island recibe el ratón, y solo en
            // la zona.
            maskItem: IslandState.open && window.mine ? surface.body : null

            IslandSurface {
                id: surface

                anchors.fill: parent

                // Las ventanas que no dibujan no cargan la vista: si no, el
                // visualizador de la música seguiría animándose en todas.
                occupant: window.drawing ? root.drawn : null
                partner: window.drawing ? root.drawnPartner : null

                // El que manda y el acompañante se dibujan con retraso; esto
                // es la verdad de AHORA: si la isla debe estar partida o no.
                // Sin separarlos, la pastilla se quedaría abierta esperando a
                // su propio temporizador en vez de empezar a encogerse.
                splitting: root.partner !== null

                shown: IslandState.open && window.mine
                owner: window.mine

                // El mismo cálculo que hace el compositor para centrarla.
                originX: Math.round((window.modelData.width - window.frameWidth) / 2)

                // Cuelga del marco de su pantalla; sin marco, del borde.
                topInset: BarVisibility.framed(window.modelData) ? window.ui.frame.thickness : 0

                // Desplegada lleva vidrio: en vivo con hyprglass; si no,
                // sobre una foto de esta pantalla.
                liveGlass: Glass.live && !Theme.glass.glassPreferPhoto
                captureScreen: window.modelData
            }
        }
    }
}