pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool isDark: false

    // Los TAMAÑOS de este archivo (alturas, radios, aire, letra) son los de
    // diseño, pensados para una pantalla de 1920 px. Los componentes no los
    // leen de aquí: los leen de su `ui` (un Metrics), que los trae escalados
    // para su pantalla. Ver "breakpoints", más abajo, y Metrics.qml.

    // Los escribe el dominio de apariencia (Appearance), igual que isDark.
    // El tema solo pinta: no los edites a mano.
    property string accentName: "blue"
    // El tamaño de la shell que elegiste en Ajustes › Apariencia: un
    // breakpoint ("xl", "2xl", "3xl", "4xl") para TODAS las pantallas, o ""
    // para que cada una use el suyo según su ancho. Ver breakpoint().
    property string sizeOverride: ""

    // Qué tan tintado va el vidrio (la barra lateral de Ajustes): 0
    // transparente, 0.5 el de siempre, 1 tintado. Ya no se elige en Ajustes:
    // se quedó fijo en el punto que te gustó.
    readonly property real glassTint: 0.25

    // Colores de acento, los de macOS. "blue" conserva tu acento de siempre.
    readonly property var accents: ({
        blue:     { light: "#0284c7", dark: "#0091ff" },
        purple:   { light: "#9a4fd0", dark: "#bf5af2" },
        pink:     { light: "#e8336d", dark: "#ff375f" },
        red:      { light: "#e0352b", dark: "#ff453a" },
        orange:   { light: "#f08a00", dark: "#ff9f0a" },
        yellow:   { light: "#e6b400", dark: "#ffd60a" },
        green:    { light: "#28a745", dark: "#32d74b" },
        graphite: { light: "#7d7d82", dark: "#98989d" }
    })

    // Liquid Glass: escala la opacidad de un vidrio. En 0.5 la deja tal cual
    // (tu look de siempre); hacia 0 baja hasta el 40 %; hacia 1 se acerca a
    // opaco. Hoy el único vidrio es la barra lateral de Ajustes: el marco y
    // todo lo que sale de él (barra, menús, Centro de control, notificaciones,
    // Spotlight y el portapapeles) es negro, como la isla.
    function glassAlpha(alpha: real): real {
        const t = Math.max(0, Math.min(1, root.glassTint));
        if (t <= 0.5)
            return alpha * (0.4 + 1.2 * t);
        return alpha + (0.96 - alpha) * (t - 0.5) * 2;
    }

    readonly property QtObject colors: QtObject {
        // --- Brand Colors and Accent Colors ---
        readonly property color accent: {
            const palette = root.accents[root.accentName] ?? root.accents.blue;
            return root.isDark ? palette.dark : palette.light;
        }

        // --- Surfaces and backgrounds ---
        readonly property color neutral: root.isDark ? "#282828" : "#f1f5f9"
        readonly property color base100: root.isDark ? "#181818" : "#ffffff"
        readonly property color base800: root.isDark ? "#f5f5f5" : "#0f172a"

        // --- Text and Content ---
        readonly property color baseContent: root.isDark ? "#a6adbb" : "#334155"

        // --- System States ---
        readonly property color info: root.isDark ? "#0088ff" : "#0284c7"
        readonly property color success: root.isDark ? "#28bf28" : "#16a34a"
        readonly property color warning: root.isDark ? "#e5a900" : "#d97706"
        readonly property color error: root.isDark ? "#dc2626" : "#b91c1c"
    }

    readonly property QtObject spacing: QtObject {
        readonly property int xs: 2
        readonly property int sm: 6
        readonly property int md: 12
        readonly property int lg: 20
    }

    readonly property QtObject font: QtObject {
        readonly property string icon: "lucide"
        readonly property string iconNerd: "JetBrainsMono Nerd Font Propo"
        // Los SF Symbols de la barra, hechos fuente a partir de los SVG reales
        // (fonts/sf-symbols.ttf). Fuente y no imagen para que salgan nítidos a
        // cualquier resolución —en 1366×768 un PNG se veía borroso—. Ver sfIcons.
        readonly property string sf: "SFShellSymbols"
        readonly property string ui: "Adwaita Sans"
        readonly property string mono: "JetBrainsMono Nerd Font"
        readonly property int small: 11
        readonly property int normal: 14
        readonly property int large: 16
    }

    // Movimiento: el rebote que usan botones, interruptores y deslizadores.
    readonly property QtObject motion: QtObject {
        readonly property int duration: 300
        readonly property var spring: [0.55, -0.04, 0.3, 1.44, 1, 1]
    }

    // Lo que va ENCIMA de una superficie oscura: los botones de la barra, los
    // menús y los mosaicos del Centro de control. Se llama "glass" por
    // historia (antes la barra eran píldoras de vidrio); hoy todo eso vive
    // sobre el negro del marco.
    readonly property QtObject glass: QtObject {
        readonly property color border: Qt.rgba(1, 1, 1, 0.18)

        // Aire entre el borde de la pestaña y un botón, arriba y abajo.
        readonly property int padding: 3

        // Dentro de un botón de la barra con texto (el reloj, la batería):
        // el aire a cada lado del contenido, y entre ícono y texto. Los
        // botones de solo ícono siguen siendo círculos del alto de la barra.
        readonly property int itemPadding: 7
        readonly property int itemSpacing: 4

        // El texto de la barra: el reloj, la app activa, el porcentaje.
        // 13 a 1920, como la barra de menús de macOS; Metrics lo achica en
        // pantallas más chicas.
        readonly property int barText: 13

        // La parte de la pestaña que queda DEBAJO del marco mide lo mismo
        // que la isla cerrada: las dos cuelgan del mismo borde y llegan a la
        // misma altura. Cambia la altura de la isla y la barra la sigue.
        readonly property int barHeight: root.island.closedHeight

        // Botones de la barra.
        readonly property int itemSize: root.glass.barHeight - root.glass.padding * 2
        readonly property color hover: Qt.rgba(1, 1, 1, 0.12)

        // Texto e íconos encima: blancos en ambos modos. Lo de abajo es
        // oscuro siempre, y base100 se invierte con isDark.
        readonly property color content: "#ffffff"
        readonly property color contentMuted: Qt.rgba(1, 1, 1, 0.6)

        // Centro de control (estilo Tahoe).
        readonly property color tile: Qt.rgba(1, 1, 1, 0.12)
        readonly property color tileHover: Qt.rgba(1, 1, 1, 0.18)
        readonly property color control: Qt.rgba(1, 1, 1, 0.18)   // círculo apagado
        readonly property color controlOn: "#ffffff"               // círculo encendido
        readonly property color track: Qt.rgba(1, 1, 1, 0.25)      // pista de deslizador
        readonly property int panelRadius: 28
        readonly property int tileRadius: 22

        // Rojo de aviso o de "borrar", sobre el negro: más suave que el de la
        // isla (#ff453a) porque aquí compite con fondos y texto blanco, no
        // con un pill que es solo suyo.
        readonly property color destructive: "#ff7b72"
    }

    // El marco: una sola figura negra alrededor de la pantalla, con dos
    // pestañas que bajan del borde de arriba y los cajones que salen de él
    // (Centro de control, calendario y menú del sistema). Es la dirección
    // "C · Marco" del lienzo "Shell orgánica"; cada medida de aquí es una de
    // las que se probaron allí.
    //
    // Dos tipos de curva, y no son la misma:
    //   ala      CÓNCAVA. Donde una pestaña o un cajón se une al marco: la
    //            figura entra hacia la pestaña en vez de hacer un ángulo.
    //   esquina  CONVEXA. La punta de la pestaña o del cajón, la de afuera.
    readonly property QtObject frame: QtObject {
        // El mismo negro que la isla: la isla cuelga del marco y las dos
        // piezas tienen que leerse como una sola.
        readonly property color fill: root.island.bg

        // Grosor del marco en los cuatro lados. En pantalla completa se va a 0.
        readonly property int thickness: 6

        // Las esquinas de la pantalla que quedan DENTRO del marco: lo que
        // ves del escritorio es un rectángulo redondeado.
        readonly property int screenRadius: 14

        // Las pestañas cerradas.
        readonly property int wing: 14
        readonly property int corner: 14
        readonly property int tabPadding: 8      // del borde de la pestaña al primer botón

        // Un cajón de la pestaña derecha abierto (Centro de control,
        // calendario): el ala crece y la punta toma el radio del panel.
        readonly property int drawerWing: 20
        readonly property int drawerCorner: root.glass.panelRadius

        // Tope de alto de una lista dentro de un cajón (redes Wi-Fi,
        // dispositivos): de ahí en adelante la lista se desplaza en vez de
        // estirar el cajón hasta el piso.
        readonly property int drawerMaxList: 320

        // El menú del sistema, que sale del borde izquierdo.
        readonly property int menuCorner: 18

        // El panel de notificaciones: el borde derecho engorda esto, de
        // arriba abajo, y las ventanas se apartan lo mismo.
        readonly property int notificationsWidth: 372

        // Los cajones de abajo (Spotlight, portapapeles): esquinas más
        // redondas que las pestañas, y se meten 2 px en el marco para que
        // no quede costura entre las dos ventanas.
        readonly property int bottomCorner: 26
        readonly property int overlap: 2

        // Spotlight: crece al centro desde un tope de 220 de ancho.
        readonly property int spotlightClosedWidth: 220
        readonly property int spotlightWidth: 640
        readonly property int spotlightMaxList: 420

        // La chuleta de atajos: más ancha que Spotlight porque lleva dos
        // columnas (las teclas y lo que hacen), y crece desde el mismo tope.
        readonly property int shortcutsWidth: 760
        readonly property int shortcutsMaxList: 440

        // El portapapeles, en la esquina.
        readonly property int clipboardWidth: 360
        readonly property int clipboardHeight: 352

        // Mission Control y los fondos: el mismo cajón de tarjetas verticales.
        // Crece desde un tope de 300 de ancho; su ancho final depende de
        // cuántas tarjetas lleva (ver deckWidth()).
        readonly property int deckClosedWidth: 300
        readonly property int cardWidth: 148
        readonly property int cardHeight: 300
        readonly property int cardRadius: 16
        readonly property int cardGap: 16
        readonly property int cardLabel: 28        // la pastilla con el nombre
        readonly property int deckSide: 28         // aire a los lados del cajón
        readonly property int deckEnd: 18          // aire arriba y abajo
        readonly property int deckHeight: root.frame.deckEnd * 2 + root.frame.cardHeight
                                          + 10 + root.frame.cardLabel
        readonly property real missionDim: 0.28    // cuánto se oscurece la pantalla
        readonly property color cardChosen: "#4db2ff"
        readonly property color cardGlow: Qt.rgba(0, 0.57, 1, 0.28)

        // El aire entre la orilla de un cajón o panel y lo que lleva dentro.
        readonly property int inset: 14

        // Escondida, la barra deja esta tira para volver a destaparla.
        readonly property int revealStrip: 2

        // Los botones encima del negro.
        readonly property color hover: root.glass.hover
        readonly property color active: Qt.rgba(1, 1, 1, 0.16)

        // El rebote: los mismos dos muelles que la isla (abrir rebasa un
        // poco y vuelve; cerrar no rebasa). Lo de en medio, para el
        // contenido, que entra cuando el cajón ya casi terminó de abrirse.
        readonly property int openDuration: root.island.openDuration
        readonly property real openOvershoot: root.island.openOvershoot
        readonly property int closeDuration: root.island.closeDuration
        readonly property int slideDuration: 250   // esconderse y destaparse
    }

    // Ventanas de aplicación (Ajustes), estilo macOS Golden Gate: claras u
    // oscuras según isDark, con la barra lateral de vidrio de borde a borde.
    // El contenido es opaco a propósito: Golden Gate devolvió la legibilidad
    // al texto, y el vidrio queda para la barra lateral.
    readonly property QtObject window: QtObject {
        readonly property color sidebar: root.isDark
            ? Qt.rgba(0.13, 0.13, 0.15, root.glassAlpha(0.8))
            : Qt.rgba(0.93, 0.93, 0.95, root.glassAlpha(0.8))
        readonly property color background: root.isDark ? "#1e1e20" : "#f5f5f7"
        readonly property color divider: root.isDark ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(0, 0, 0, 0.1)

        // Los grupos redondeados del contenido.
        readonly property color group: root.isDark ? "#2a2a2c" : "#ffffff"
        readonly property color groupBorder: root.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06)
        readonly property color separator: root.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

        readonly property color text: root.isDark ? "#f5f5f7" : "#1d1d1f"
        readonly property color textMuted: root.isDark ? "#98989d" : "#6e6e73"
        readonly property color hover: root.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.045)

        // Controles: fondo de buscador y segmentados, y lo que va "encima"
        // (segmento elegido, botones, perilla).
        readonly property color control: root.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)
        readonly property color controlRaised: root.isDark ? "#5b5b5f" : "#ffffff"
        readonly property color controlBorder: root.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.12)
        // Texto de los botones destructivos (Restablecer, Olvidar). En oscuro
        // el rojo de error se pierde sobre el gris del botón: va uno más claro.
        readonly property color destructive: root.isDark ? "#ff7b72" : "#b91c1c"
        readonly property color track: root.isDark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.1)
        readonly property color knob: "#ffffff"
        readonly property color shadow: Qt.rgba(0, 0, 0, root.isDark ? 0.45 : 0.16)

        // Los tres botones de ventana. Apagado = el gris de macOS.
        readonly property color closeButton: "#ff5f57"
        readonly property color minimizeButton: "#febc2e"
        readonly property color zoomButton: "#28c840"
        readonly property color buttonOff: root.isDark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)

        readonly property int sidebarWidth: 236
        readonly property int toolbarHeight: 52
        readonly property int contentWidth: 600   // ancho máximo de una página
        readonly property int radius: 12          // grupos
        readonly property int rowHeight: 42

        readonly property int fontBody: 13
        readonly property int fontCaption: 11
        readonly property int fontTitle: 15
        readonly property int fontHero: 22
    }

    // ── breakpoints ───────────────────────────────────────────────
    //
    // Los de Tailwind, por ancho mínimo de pantalla en px lógicos (lo que
    // queda después de la escala del monitor en Hyprland), más dos propios
    // para escritorio, como se agregan en Tailwind con --breakpoint-3xl:
    //
    //   sm 640 · md 768 · lg 1024 · xl 1280 · 2xl 1536 · 3xl 1920 · 4xl 2560
    //
    // Una laptop de 1366 cae en xl, un monitor de 1080p en 3xl y uno de 2K
    // en 4xl. Todos los tamaños de este archivo son de diseño para 3xl; cada
    // pantalla los recibe escalados en un Metrics (ver Metrics.qml).
    readonly property var breakpoints: ({
        sm: 640,
        md: 768,
        lg: 1024,
        xl: 1280,
        "2xl": 1536,
        "3xl": 1920,
        "4xl": 2560
    })
    readonly property var breakpointOrder: ["base", "sm", "md", "lg", "xl", "2xl", "3xl", "4xl"]

    // El breakpoint con el que se dibuja una pantalla de `width` px: el que
    // elegiste en Ajustes (sizeOverride), o si está en Automático, el que le
    // toca por su ancho.
    function breakpoint(width: real): string {
        if (root.breakpointOrder.indexOf(root.sizeOverride) > 0)
            return root.sizeOverride;
        return root.autoBreakpoint(width);
    }

    // El que le toca a una pantalla de `width` px por su ancho. 0 (la
    // pantalla todavía no se sabe, en el primer instante de una ventana)
    // cuenta como 3xl: los tamaños de diseño, sin saltos raros mientras
    // llega el dato.
    function autoBreakpoint(width: real): string {
        if (!(width > 0))
            return "3xl";
        let name = "base";
        for (let i = 1; i < root.breakpointOrder.length; ++i) {
            const candidate = root.breakpointOrder[i];
            if (width >= root.breakpoints[candidate])
                name = candidate;
        }
        return name;
    }

    // Las medidas para una pantalla de `width` px. Hay un Metrics por
    // breakpoint, creado la primera vez que se pide y reutilizado después:
    // pedirlo en cada componente no cuesta nada.
    property Component _metricsType: Component {
        Metrics {}
    }
    property var _metricsCache: ({})

    function metrics(width: real): Metrics {
        // Sin ancho (Screen.width llega en 0 dentro de algunas ventanas de
        // capa), se usa la pantalla que reporta Quickshell: la más angosta,
        // para que en una laptop nunca se quede con las medidas de 1080p.
        if (!(width > 0)) {
            const screens = Quickshell.screens;
            for (let i = 0; i < screens.length; ++i) {
                if (screens[i].width > 0 && (!(width > 0) || screens[i].width < width))
                    width = screens[i].width;
            }
        }
        const name = root.breakpoint(width);
        let cached = root._metricsCache[name];
        if (!cached) {
            cached = root._metricsType.createObject(root, { breakpoint: name });
            root._metricsCache[name] = cached;
        }
        return cached;
    }

    // Lo mismo, por el nombre de la pantalla (el de Hyprland, "eDP-1",
    // "HDMI-A-1"). Para lo que no vive dentro de una ventana pero se dibuja
    // en una: los ocupantes de la isla y los cajones que salen en el monitor
    // enfocado.
    function metricsFor(screenName: string): Metrics {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; ++i) {
            if (screens[i].name === screenName)
                return root.metrics(screens[i].width);
        }
        return root.metrics(screens.length > 0 ? screens[0].width : 0);
    }

    // SF Symbols reales (los de la barra, estilo macOS), hechos FUENTE a partir
    // de los SVG de Apple: fonts/sf-symbols.ttf, familia "SFShellSymbols". Se
    // usan como cualquier glifo —Icon con font.family: Theme.font.sf— así que se
    // tiñen con `color` y salen nítidos a cualquier resolución (un PNG se veía
    // borroso en 1366×768). Cada símbolo es un carácter del área de uso privado.
    // La batería NO está aquí: se dibuja con BatteryMeter, que se llena de
    // verdad y cambia de color por estado.
    readonly property QtObject sfIcons: QtObject {
        readonly property string wifi: "\ue900"
        readonly property string wifiSlash: "\ue901"
        readonly property string search: "\ue902"
        readonly property string controlCenter: "\ue903"
        readonly property string bell: "\ue904"
    }

    // SF tiene un solo símbolo de Wi-Fi (no uno por barra de señal, como Lucide):
    // el wifi lleno cuando hay red, y el tachado cuando el radio está apagado.
    function sfWifiIcon(level: string): string {
        return level === "off" ? root.sfIcons.wifiSlash : root.sfIcons.wifi;
    }

    // El ícono de batería para un nivel de 0 a 1: cargando gana; de 60 % para
    // arriba, llena; hasta 20 %, baja. Lo usan los AirPods, los teclados y el
    // iPhone, en la isla y en Ajustes.
    function batteryIcon(level: real, charging: bool): string {
        const glyphs = root.systemIcons.batteryLevel;
        if (charging)
            return glyphs.charging;
        if (level > 0.6)
            return glyphs.full;
        if (level > 0.2)
            return glyphs.medium;
        return glyphs.low;
    }

    // ── la batería dibujada ───────────────────────────────────────
    //
    // Se mide con el tamaño de letra al que acompaña, nunca en píxeles
    // fijos. La razón no es de estilo: en esta shell las cajas y el texto
    // escalan con FACTORES DISTINTOS entre breakpoints (px() y text()), así
    // que una batería medida en píxeles y el porcentaje de al lado se van
    // separando de una pantalla a otra. Midiéndola con la letra, crecen
    // juntos siempre.
    //
    // Es, además, cómo funciona en iOS: ahí la batería es un símbolo de la
    // fuente, no una imagen, y por eso sigue al texto.
    function meterBody(fontSize: real): int {
        return Math.round(fontSize * root.island.meterRatio);
    }

    function meterTall(fontSize: real): int {
        return Math.round(fontSize);
    }

    function meterNub(fontSize: real): int {
        return Math.max(2, Math.round(fontSize * root.island.meterNubRatio));
    }

    // Lo que ocupa entera, punta incluida: lo que hay que reservarle.
    function meterSpan(fontSize: real): int {
        return root.meterBody(fontSize) + Math.round(root.meterNub(fontSize) * 1.5);
    }

    // El aro de los AirPods, también medido con la letra.
    function ringSize(fontSize: real): int {
        return Math.round(fontSize * root.island.ringRatio);
    }

    function ringThickness(fontSize: real): int {
        return Math.max(2, Math.round(fontSize * root.island.ringThicknessRatio));
    }

    // De qué color va la batería.
    //
    // El orden importa, y es el de iOS: el modo de ahorro manda sobre todo
    // —por eso sale ámbar aunque esté cargando— y el nivel crítico manda
    // sobre el cargador. Se ve en el propio iPhone: al 2 % cargando con
    // ahorro sale ámbar, y al 3 % cargando sin ahorro sale rojo.
    function batteryTint(level: real, charging: bool, saving: bool): color {
        if (saving)
            return root.island.batteryLow;
        if (level >= 0 && level <= 0.05)
            return root.island.batteryCritical;
        if (charging)
            return root.island.batteryGood;
        if (level >= 0 && level <= 0.2)
            return root.island.batteryLow;
        return root.island.fg;
    }

    readonly property QtObject systemIcons: QtObject {
        // El logo de Arch es un glifo de Nerd Font: su tamaño va por `ink`
        // (lo que mide el DIBUJO), no por tamaño de fuente. Ver Icon.qml.
        readonly property var arch: ({
            icon: "\udb82\udcc7",   // nf-md-arch (U+F08C7), como par sustituto
            ink: 17,
            family: root.font.iconNerd
        })

        readonly property string squirrel: ""
        readonly property string search: ""
        readonly property string calendar: ""
        readonly property string controlCenter: ""
        readonly property string lock: ""
        readonly property string chevronLeft: ""
        readonly property string chevronRight: ""

        readonly property string mic: ""
        readonly property string micOff: ""
        readonly property string sunDim: ""
        readonly property string sun: ""
        readonly property string moon: ""
        readonly property string darkMode: ""
        readonly property string stayAwake: ""
        readonly property string screenshot: ""
        readonly property string colorPicker: ""
        readonly property string audioOutput: ""
        readonly property string music: ""

        // Ajustes. Van como \uXXXX a propósito: los glifos de Lucide son
        // caracteres de uso privado y se pierden al copiarlos por el chat;
        // el código escapado llega siempre igual.
        readonly property string settings: "\ue154"       // Lucide: settings
        readonly property string bell: "\ue059"           // bell
        readonly property string monitor: "\ue11d"        // monitor
        readonly property string panelTop: "\ue435"       // panel-top
        readonly property string island: "\ue376"         // rectangle-horizontal
        readonly property string info: "\ue0f9"           // info
        readonly property string check: "\ue06c"          // check
        // Wi-Fi: el botón de "más" de cada red y la ruedita de "buscando".
        readonly property string more: "\ue0b6"           // ellipsis
        readonly property string spinner: "\ue109"        // loader
        // Red (cable): el servicio, la sección y el botón de ayuda.
        readonly property string ethernet: "\ue61f"       // chevrons-left-right-ellipsis
        readonly property string globe: "\ue0e8"          // globe
        // General › Acerca de y Actualización de software.
        readonly property string laptop: "\ue1cd"         // laptop
        readonly property string softwareUpdate: "\ue145" // refresh-cw
        readonly property string upToDate: "\ue226"       // check-circle-2
        readonly property string gitBranch: "\ue0e2"      // git-branch
        readonly property string copy: "\ue09e"           // copy
        readonly property string upDown: "\ue211"         // chevrons-up-down
        readonly property string xMark: "\ue1b2"          // x
        readonly property string minus: "\ue11c"          // minus
        readonly property string plus: "\ue13d"           // plus
        readonly property string clearField: "\ue084"     // circle-x
        readonly property string trash: "\ue18e"          // trash-2
        readonly property string history: "\ue1f5"        // history
        readonly property string warmth: "\ue188"         // thermometer-sun
        readonly property string phoneCall: "\ue134"      // phone-call
        readonly property string scanning: "\ue1ba"       // bluetooth-searching
        readonly property string cpu: "\ue0a9"            // cpu
        readonly property string memory: "\ue445"         // memory-stick
        readonly property string gpu: "\ue66a"            // gpu
        readonly property string clock: "\ue250"          // clock-3
        readonly property string user: "\ue19f"           // user

        // Pantallas.
        readonly property string monitorCheck: "\ue482"   // monitor-check
        readonly property string monitorOff: "\ue1dc"     // monitor-off
        readonly property string rotate: "\ue149"         // rotate-cw
        readonly property string mirror: "\ue09e"         // copy
        readonly property string resolution: "\ue2ec"     // scaling
        readonly property string vrr: "\ue1b4"            // zap

        // AirPods (Lucide): modos de ruido, conversación y modo Apple. Su
        // batería usa la de todos (batteryLevel).
        readonly property var airpods: ({
            off: "\ue401",            // circle-off
            transparency: "\ue382",   // ear
            adaptive: "\ue412",       // sparkles
            anc: "\ue383",            // ear-off
            conversation: "\ue51e",   // speech
            appleMode: "\ue34e"       // apple
        })

        // Teclado: Ajustes › Teclado, la hoja de emparejamiento y la isla.
        readonly property string functionKeys: "\ue22d"   // function-square
        readonly property string command: "\ue09a"        // command
        readonly property string swapKeys: "\ue24a"       // arrow-left-right
        readonly property string languages: "\ue0fe"      // languages
        readonly property string launchpad: "\ue0ff"      // layout-grid
        readonly property string warning: "\ue193"        // alert-triangle

        // Batería, de todo lo que la tiene (AirPods, teclados, el iPhone).
        // Cuál toca según el nivel lo decide Theme.batteryIcon().
        readonly property var batteryLevel: ({
            full: "\ue055",      // battery-full
            medium: "\ue057",    // battery-medium
            low: "\ue056",       // battery-low
            charging: "\ue054",  // battery-charging
            warning: "\ue3ac"    // battery-warning
        })

        // Spotlight: los chips de modo y el glifo de respaldo de cada tipo de
        // resultado (cuando el tema de íconos no trae uno).
        readonly property var launcher: ({
            all: "\ue151",         // search
            apps: "\ue0ff",        // layout-grid
            files: "\ue0d7",       // folder
            clipboard: "\ue085",   // clipboard
            file: "\ue0c0",        // file
            image: "\ue0f6",       // image
            text: "\ue0cc",        // file-text
            web: "\ue0e8",         // globe
            link: "\ue102",        // link
            command: "\ue181",     // terminal
            code: "\ue093",        // code
            enter: "\ue0a1"        // corner-down-left
        })

        // Responder un mensaje desde la isla: mandar, y mientras se manda.
        readonly property string send: "\ue152"          // send
        readonly property string sending: "\ue109"       // loader

        // Llamada en curso (Lucide). Colgar es el mismo teléfono, girado.
        readonly property var call: ({
            phone: "\ue133",         // phone
            speaker: "\ue1ab",       // volume-2
            mic: "\ue118",           // mic
            micOff: "\ue119",        // mic-off
            more: "\ue0b6"           // ellipsis
        })

        // Menú de Arch (antes iban vacíos: sus glifos se perdieron al copiarlos).
        readonly property string forceQuit: "\ue084"      // circle-x
        readonly property string restart: "\ue148"        // rotate-ccw
        readonly property string power: "\ue140"          // power
        readonly property string logout: "\ue10e"         // log-out

        // Los del reproductor de la isla: rellenos, como los de macOS. Son de
        // la Nerd Font (Font Awesome), no de Lucide, que solo tiene contornos.
        readonly property var transport: ({
            play: "\uf04b",       // fa-play
            pause: "\uf04c",      // fa-pause
            previous: "\uf04a",   // fa-backward
            next: "\uf04e"        // fa-forward
        })

        readonly property var media: ({
            play: "",
            pause: "",
            previous: "",
            next: ""
        })

        // Sin carátula: lo que suena, según Player.kind (Lucide).
        readonly property var cover: ({
            music: "\ue122",      // music (el mismo de `music`)
            video: "\ue5ec"       // tv-minimal-play
        })

        readonly property var volume: ({
            muted: "",
            low: "",
            medium: "",
            high: ""   
        })

        readonly property var wifi: ({
            high: "",
            medium: "",
            low: "",
            none: "",
            off: ""
        })

        readonly property var bluetooth: ({
            on: "",
            off: ""
        })

        readonly property var device: ({
            speaker: "",   
            headphones: "",
            display: "",
            phone: "",
            keyboard: "",
            mouse: "",
            gamepad: "",
            laptop: "",
            bluetooth: ""
        })
    }

    readonly property QtObject island: QtObject {
        // Cerrada y abierta. Las medidas INCLUYEN las alas. Con el marco, las
        // alas pasaron a ser las de las pestañas (Theme.frame.wing), así que
        // el total creció justo lo que crecieron ellas: el ancho entre las
        // dos curvas sigue siendo el de Boring Notch (173 cerrada, 602
        // abierta) y, abierta, el alto que queda debajo de las alas también
        // (171). Las vistas de los ocupantes no se enteran del cambio.
        readonly property int minWidth: 201
        readonly property int closedHeight: 32
        readonly property int openWidth: 648
        readonly property int openHeight: 194

        // Las de arriba son las alas (cóncavas), las de abajo el cuerpo.
        // Los cuatro valores crecen al desplegarse.
        readonly property int closedTopRadius: 14
        readonly property int closedBottomRadius: 14
        readonly property int openTopRadius: 23
        readonly property int openBottomRadius: 24

        // La carátula: 20/4 plegada; desplegada, grande como en el
        // reproductor de macOS, casi del alto de la isla.
        readonly property int artClosed: 20
        readonly property int artClosedRadius: 4
        readonly property int artOpen: 136
        readonly property int artOpenRadius: 10

        // El desplegado con imagen, el del reproductor y el de las
        // notificaciones: la imagen grande a la izquierda y, a su lado y
        // dentro de su altura, el texto. Las dos vistas leen de aquí para
        // verse de la misma familia.
        readonly property int openStart: 16       // borde → imagen (aire para su halo)
        readonly property int openEnd: 14         // texto → borde derecho
        readonly property int openBottom: 18      // por encima de la curva de abajo
        readonly property int openGap: 18         // imagen → texto
        readonly property int openTitle: 17       // la canción, quien escribe
        readonly property int openSubtitle: 13    // el artista, el mensaje
        readonly property int openCaption: 11     // el programa o la app, en la esquina

        readonly property int spacing: 16

        // Los avisos de una línea de un aparato (AirPods, teclados): las
        // medidas que comparten la vista (DevicePeek) y la cuenta del ancho
        // (PeekWidth). Cambiar una aquí cambia las dos.
        readonly property int peekEdge: 12        // aire a cada lado
        readonly property int peekGlyph: 14       // los íconos
        readonly property int peekGap: 8          // ícono → nombre
        readonly property int peekSplit: 16       // nombre → lo de la derecha
        readonly property int peekIconGap: 6      // ícono → texto, a la derecha
        readonly property int peekText: 12
        readonly property int peekMaxWidth: 476   // más allá, el nombre se corta (alas incluidas)

        // ── el aviso de batería ───────────────────────────────
        //
        // Más alto que un aviso normal porque lleva dos líneas (el nivel y
        // el modo de ahorro), como el de iOS. Y mucho más redondeado: a esta
        // altura, el radio de un notch de una línea lo dejaría cuadrado.
        readonly property int alertHeight: 60
        readonly property int alertRadius: 27
        readonly property int alertEdge: 20
        readonly property int alertTitle: 15
        readonly property int alertSubtitle: 14

        // La batería dibujada no tiene tamaño propio: se mide con la LETRA
        // que la acompaña (ver meterBody y compañía, más abajo). Esto es la
        // proporción, no píxeles — el cuerpo mide el doble de ancho que alto,
        // y el alto es el de la letra.
        readonly property real meterRatio: 2.0
        readonly property real meterNubRatio: 0.16

        // El anillo de los AirPods: iOS no les pone la batería horizontal
        // sino un aro. El diámetro y el grosor salen de la letra, igual que
        // la batería, para que crezcan con el texto y no en píxeles fijos.
        readonly property real ringRatio: 1.9
        readonly property real ringThicknessRatio: 0.26

        // La cápsula de color que la rodea en el aviso.
        readonly property int badgeWidth: 54
        readonly property int badgeHeight: 40

        // Los tres estados, con los colores de sistema de Apple: verde
        // cargando, ámbar en ahorro o con poca, rojo al límite.
        readonly property color batteryGood: "#30d158"
        readonly property color batteryLow: "#f5c84c"
        readonly property color batteryCritical: "#ff453a"
        // ── partida en dos ────────────────────────────────────
        // Cuando dos ocupantes la quieren a la vez: a la izquierda el que
        // manda, a la derecha una pastilla con el símbolo del otro. El ancho
        // es hueco + ala a cada lado (36 + 14 + 14): la parte útil sale
        // cuadrada contra los 32 de alto, que es lo que la hace leerse como
        // un botón redondo y no como una isla chiquita.
        readonly property int splitGap: 12
        readonly property int compactWidth: 64
        readonly property int compactGlyph: 15
        readonly property int splitDuration: 440

        readonly property color bg: "#000000"
        readonly property color fg: "#f2f2f7"
        readonly property color muted: Qt.rgba(1, 1, 1, 0.55)
        readonly property color track: Qt.rgba(1, 1, 1, 0.22)

        // El verde de la llamada en curso, como el ícono de Teléfono del
        // iPhone (no el verde de acento de Ajustes: ese es el de macOS).
        readonly property color callGreen: "#30d158"

        // Abrir rebasa un poco y vuelve; cerrar no rebasa nada. Son sus dos
        // muelles: amortiguación 0.8 al abrir, 1.0 al cerrar. El 0.65 de
        // rebase en OutBack da ese 1.5 % de sobrepaso, no el 10 % del valor
        // por defecto de Qt.
        readonly property int openDuration: 420
        readonly property real openOvershoot: 0.65
        readonly property int closeDuration: 380

        // Entrada y salida desde el borde de la pantalla.
        readonly property int enterDuration: 420
        readonly property int exitDuration: 260

        readonly property int contentDuration: 180
    }
}
