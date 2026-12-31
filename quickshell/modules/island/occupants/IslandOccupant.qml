// El contrato de un ocupante: todo lo que el árbitro necesita saber de él.
//
// Es un QtObject y no un Item, y esa es la decisión importante del archivo. La
// LÓGICA vive una sola vez; la VISTA la instancia cada ventana desde `view`.
// Si el ocupante fuera un item visual habría una copia de su temporizador y de
// sus Connections por cada monitor, y con dos monitores el volumen se pediría
// dos veces.
//
// Vive junto a sus implementaciones, y no en la carpeta de arriba, para que un
// ocupante no tenga que importar el módulo que lo contiene.
//
// Y NO importa el tema a propósito. Esto define qué es un ocupante, no cómo se
// ve; sus valores por defecto son parte del contrato.

import QtQuick
import qs.domain.island
import qs.domain.power

QtObject {
    id: root

    // Lo que se declare dentro de un ocupante —Timer, Connections— cae aquí.
    // Un QtObject no trae propiedad por defecto, así que hay que dársela.
    default property list<QtObject> resources

    required property string name

    // Gana el mayor. 0 sería el fondo de armario.
    property int priority: 50

    // ¿quiere la island ahora mismo?
    property bool active: false

    // ── plegado ───────────────────────────────────────────────────
    // Valores de respaldo (cada ocupante pone los suyos). Son los de
    // Theme.island, alas incluidas; aquí van a mano porque este archivo no
    // importa el tema.
    property int contentWidth: 201
    property int contentHeight: 32

    // Cuánto se redondea abajo cuando está plegado. 0 = el del tema.
    //
    // Existe por el aviso de batería: es mucho más alto que los demás (dos
    // líneas), y con el radio de un notch de una línea se vería cuadrado. El
    // redondeo de una píldora depende de su altura, así que quien decide la
    // altura tiene que poder decidir el radio.
    property int contentBottomRadius: 0

    // La vista, instanciada por cada ventana. Al declararla DENTRO del archivo
    // del ocupante puede leer sus propiedades directamente: un Component se
    // lleva consigo el ámbito donde se escribió, no el del Loader que lo carga.
    property Component view: null

    // ── de acompañante (la isla partida) ──────────────────────────
    //
    // Cuando otro manda y este también tiene algo que decir, este sale a la
    // derecha en una pastilla chica. Ahí no cabe una vista: cabe un símbolo.
    //
    // Con poner `compactGlyph` basta, y por eso es una cadena y no un
    // Component: el que acompaña casi nunca necesita dibujar nada propio, y
    // pedirle un Component a cada ocupante para poner un ícono sería nueve
    // archivos de ceremonia. `compactView` queda para quien sí (el
    // reproductor pone su carátula).
    //
    // Sin ninguno de los dos, el ocupante no acompaña: manda o no sale.
    property string compactGlyph: ""
    property Component compactView: null

    // De qué fuente sale el símbolo. Vacío = la de íconos del tema. Lo llena
    // quien saque sus símbolos de otro lado: el de una notificación es el de
    // la app que notificó, y puede venir de una Nerd Font.
    property string compactGlyphFamily: ""

    readonly property bool compactable: root.compactGlyph !== "" || root.compactView !== null

    // El ancho de la pastilla, alas incluidas. El valor de Theme.island
    // (64 = 36 de hueco + 14 de ala a cada lado); a mano, como los demás
    // respaldos, porque este archivo no importa el tema.
    property int compactWidth: 64

    // ── desplegado ────────────────────────────────────────────────
    property bool expandable: false
    property bool expanded: false

    property int expandedWidth: 648
    property int expandedHeight: 194
    property Component expandedView: null

    readonly property bool isExpanded: root.expandable && root.expanded

    // Lo que el cuerpo de la island tiene que medir y dibujar AHORA.
    readonly property int currentWidth: root.isExpanded ? root.expandedWidth
                                                        : root.contentWidth
    readonly property int currentHeight: root.isExpanded ? root.expandedHeight
                                                         : root.contentHeight
    readonly property Component currentView: root.isExpanded ? root.expandedView
                                                             : root.view

    // Desplegado, nadie le quita la island.
    readonly property int effectivePriority: root.isExpanded ? 1000 : root.priority

    // El impulso al interactuar (domain/power/Boost) se pide solo donde
    // actúas TÚ: el clic y el ratón encima. `expanded` también cambia sin ti
    // (una llamada entrante, un archivo recibido), y eso no se impulsa. Y solo
    // cuando de verdad cambia algo: cruzar la isla sin que se despliegue, o
    // volver a una tarjeta que ya estaba abierta, no anima nada.
    function toggleExpanded(): void {
        if (!root.expandable)
            return;
        root.expanded = !root.expanded;
        Boost.request(root.expanded ? "open" : "close");
    }

    function collapse(): void {
        hoverIn.stop();
        hoverWarm.stop();
        hoverOut.stop();
        root.expanded = false;
    }

    // ── abrir al pasar el ratón ───────────────────────────────────
    //
    // Los dos retardos no son adorno. Sin el de entrada, cruzar la pantalla por
    // arriba te abre la tarjeta de golpe; sin el de salida, rozar el borde
    // mientras bajas el ratón la cierra a media animación. Los 300 ms de
    // entrada son el `minimumHoverDuration` de Boring Notch.
    property bool expandOnHover: false
    property int hoverEnterDelay: 300
    property int hoverExitDelay: 380

    // Quién tiene el ratón se pregunta por NOMBRE: con la isla partida hay dos
    // cuerpos, y cada uno despliega el suyo.
    readonly property bool pointerInside: IslandState.hoveredOccupant === root.name

    onPointerInsideChanged: {
        // `IslandOccupants.expandOnHover` es el interruptor de Ajustes, para
        // todos a la vez; `root.expandOnHover`, lo que quiere cada ocupante
        // (una llamada nunca se abre por hover). Tienen que estar los dos.
        if (!root.expandable || !root.expandOnHover || !IslandOccupants.expandOnHover)
            return;

        if (root.pointerInside) {
            hoverOut.stop();
            hoverIn.restart();
            if (Boost.live && !root.expanded)
                hoverWarm.restart();
            return;
        }

        hoverIn.stop();
        hoverWarm.stop();
        hoverOut.restart();
    }

    property Timer _hoverIn: Timer {
        id: hoverIn
        interval: root.hoverEnterDelay
        repeat: false

        onTriggered: {
            if (root.expanded)
                return;
            root.expanded = true;
            Boost.request("open");
        }
    }

    // Un poco antes de desplegarse, avisa: para cuando abre, el procesador ya
    // está despierto.
    property Timer _hoverWarm: Timer {
        id: hoverWarm
        interval: Math.max(1, root.hoverEnterDelay - 80)
        repeat: false

        onTriggered: {
            if (!root.expanded)
                Boost.request("warm");
        }
    }

    property Timer _hoverOut: Timer {
        id: hoverOut
        interval: root.hoverExitDelay
        repeat: false
        onTriggered: {
            if (!root.expanded)
                return;
            root.expanded = false;
            Boost.request("close");
        }
    }

    // ── los que se van solos ──────────────────────────────────────
    //
    // `poke()` pide la island por `timeout` ms y cada llamada reinicia la
    // cuenta. El reloj no corre mientras el ratón esté encima ni con la vista
    // desplegada: nadie quiere que se le cierre en la cara lo que está mirando.
    //
    // Se llama `ephemeral` y no `transient` porque esa segunda es palabra
    // reservada: QML hereda de JavaScript un montón de nombres que ES3 reservó
    // "para el futuro" y nunca liberó.
    property bool ephemeral: false
    property int timeout: 2200

    function poke(): void {
        root.active = true;
        if (root.ephemeral)
            retreat.restart();
    }

    property Timer _retreat: Timer {
        id: retreat
        interval: root.timeout
        repeat: false

        onTriggered: {
            const busy = root.isExpanded || root.pointerInside;

            if (busy) {
                retreat.restart();
                return;
            }
            root.active = false;
        }
    }
}