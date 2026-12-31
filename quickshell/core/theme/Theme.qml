pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool isDark: false

    // Liquid Glass apagado (Ajustes › Apariencia): los paneles de la shell
    // van en negro entero, sin vidrio en vivo ni foto. Lo escribe el dominio
    // (domain/desktop/Glass), igual que isDark: el tema solo pinta.
    property bool solidPanels: false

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
    // Con Liquid Glass apagado (solidPanels), mate: opaco del todo.
    function glassAlpha(alpha: real): real {
        if (root.solidPanels)
            return 1;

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
        // Los iconos de la shell, en SF Symbols reales hechos fuente
        // (fonts/sf-symbols.ttf) a partir de los SVG de Apple. Fuente y no imagen
        // para que salgan nítidos a cualquier resolución —en 1366×768 un PNG se
        // veía borroso—. El logo de Arch no lo tiene Apple: usa iconNerd.
        readonly property string icon: "SFShellSymbols"
        readonly property string iconNerd: "JetBrainsMono Nerd Font Propo"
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

        // Lo que flota solo, sin el marco detrás (las notificaciones). Es el
        // negro del marco, sin contorno: las tarjetas van con FloatingSurface
        // (negro arriba que se aclara hasta `floatingFade` abajo, a partir de
        // `floatingSolidUntil`); las pastillas sueltas, con estos dos.
        readonly property real floatingSolidUntil: 0.35
        readonly property real floatingFade: 0.72

        // Con liquid glass, menos negro encima para que el vidrio se vea:
        // arriba y abajo. Con hyprglass (en vivo) y con la foto (el shader
        // floatingglass.frag). Más alto = más oscuro y más legible.
        readonly property real floatingLiveTop: 0.62
        readonly property real floatingLiveBottom: 0.42
        readonly property real floatingPhotoTop: 0.6
        readonly property real floatingPhotoBottom: 0.4
        // El canto de lente de las piezas sueltas: más angosto que el de los
        // cajones, que son mucho más grandes.
        readonly property real floatingBevel: 20
        readonly property real floatingRefraction: 16
        readonly property color floating: Qt.rgba(0, 0, 0, 0.86)
        readonly property color floatingHover: Qt.rgba(0.14, 0.14, 0.14, 0.9)
        readonly property color control: Qt.rgba(1, 1, 1, 0.18)   // círculo apagado
        readonly property color controlOn: "#ffffff"               // círculo encendido
        readonly property color track: Qt.rgba(1, 1, 1, 0.25)      // pista de deslizador
        readonly property int panelRadius: 28
        readonly property int tileRadius: 22

        // ── Liquid glass (cajones del marco y portapapeles) ──
        // Ver atoms/LiquidGlass.qml y shaders/liquidglass.frag.
        //
        // Como lo corrigió Apple (referencia: el panel de Siri de macOS):
        // vidrio ESCARCHADO, oscuro y vivo, no transparente con lente. Lo de
        // atrás se ve en manchas de color, nunca nítido, para que el texto se
        // lea; el negro baja parejo de arriba abajo y nunca llega a cero; y
        // la orilla no dobla ni separa colores.
        //
        // El negro baja en línea recta desde el lado pegado al marco (1)
        // hasta la orilla libre (glassEdgeAlpha). Medido en la referencia:
        // ~99 % arriba, ~60 % a la mitad, ~25 % abajo. `glassSolidUntil`
        // deja un tramo negro entero antes de empezar a bajar (0 = ninguno).
        readonly property real glassSolidUntil: 0.0
        // Cuánto negro queda en la orilla libre (0 = vidrio limpio). Más que
        // en vivo (glassLiveEdgeAlpha): con un fondo de color fuerte, la foto
        // teñía el cajón entero.
        readonly property real glassEdgeAlpha: 0.45
        // El canto: qué tan ancho es (px) y cuánto dobla lo de atrás (px).
        // En 0: la orilla ya no hace de lente.
        readonly property real glassBevel: 56
        readonly property real glassRefraction: 0
        // Separación de colores en el canto, como un prisma (px). 0 = no.
        readonly property real glassAberration: 0
        // Colores de atrás más vivos (1 = igual). Sin avivar, por lo mismo.
        readonly property real glassSaturation: 1.0
        // Lupa: todo el vidrio agranda lo de atrás (1 = igual).
        readonly property real glassMagnify: 1.0
        // Desenfoque de lo de atrás (0–1 de MultiEffect, sobre glassBlurMax).
        readonly property real glassBlur: 0.5
        readonly property int glassBlurMax: 64
        // Con hyprglass (vidrio en vivo del compositor): el mismo negro en la
        // orilla. Hyprland solo pone vidrio donde la capa tiene algo visible
        // (mask_threshold en hypr/theme/config/glass.lua), así que no puede
        // bajar a 0; con la referencia ya no hace falta que baje tanto.
        readonly property real glassLiveEdgeAlpha: 0.22
        // Con hyprglass cargado, usar de todos modos la versión con foto
        // (lupa incluida, pero sin movimiento).
        readonly property bool glassPreferPhoto: false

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

        // El portapapeles, en la esquina. Alto para unas siete filas de 50,
        // como el de macOS.
        readonly property int clipboardWidth: 380
        readonly property int clipboardHeight: 420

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

    // El indicador de Bloq Mayús de macOS Sonoma: una pastilla azul con ⇪
    // debajo del cursor de texto mientras Bloq Mayús está activado. La dibuja
    // data/input/caps-caret.c con estas medidas (se las pasa
    // domain/input/CapsLock), escaladas con la pantalla (ver Metrics).
    readonly property QtObject capsLock: QtObject {
        readonly property string icon: "\uec77"   // SF: capslock
        readonly property int width: 34
        readonly property int height: 24
        readonly property int iconSize: 14
        readonly property int below: 6           // del cursor de texto a la pastilla

        readonly property int openDuration: 260
        readonly property real openOvershoot: 1.6
        readonly property int closeDuration: 160
    }

    // La burbuja de la autocorrección, como la de macOS: debajo del cursor de
    // texto, la palabra buena en el color de acento y una × para rechazarla.
    // La dibuja data/input/caps-caret.c con estas medidas (se las pasa
    // domain/input/Autocorrect); la distancia al cursor y la animación son las
    // de capsLock.
    readonly property QtObject autocorrect: QtObject {
        readonly property int height: 28
        readonly property int fontSize: 14
        readonly property color background: root.isDark ? "#fa2c2c2e" : "#faffffff"
        readonly property color border: root.isDark ? "#26ffffff" : "#1f000000"
        readonly property color close: root.isDark ? "#80ffffff" : "#66000000"
    }

    // La tira de uso de IA (modules/usage): un anillo por CLI, a media
    // altura del borde derecho, y un globo con el detalle al pasar el cursor.
    // Medidas base, escaladas con la pantalla (ui.px).
    //
    // Cuánto sale del marco NO está aquí: es glass.barHeight, lo mismo que
    // bajan la barra y la isla. Sus esquinas son las de la barra (frame.corner).
    readonly property QtObject usage: QtObject {
        readonly property int pad: 12             // arriba y abajo de los anillos
        readonly property int item: 52            // alto de cada anillo con su %
        readonly property int itemSingle: 66      // con un solo CLI: lleva el tiempo debajo
        readonly property int ring: 28
        readonly property real ringStroke: 2.5
        readonly property int logo: 17            // el logo dentro del anillo

        // La pestaña de Ajustes, bajo la tira. Con estas medidas queda a
        // unos 4 px de la tira y del ala por igual.
        readonly property int gearSize: 22        // el círculo
        readonly property int gearX: 15           // su centro, desde la orilla izquierda de la tira
        readonly property int gearY: 15           // y desde el final de la tira
        readonly property int gearIcon: 14
        readonly property real gearHintStroke: 2.5   // el arquito de reposo
        readonly property int gearOpen: 260
        readonly property int gearClose: 180

        // Las uniones con el marco: alas largas (bajan mucho, entran poco).
        readonly property int wingX: 14
        readonly property int wingY: 40

        readonly property int bubbleWidth: 280      // cabe "Semana · todos los modelos" con su %
        readonly property int bubbleGap: 20       // de la tira al globo
        readonly property int bubbleCorner: 20
        readonly property int bubbleTip: 14       // cuánto sale el pico

        // Qué tan lleno va: hasta 50 %, hasta 70 % y de ahí en adelante.
        readonly property color low: "#2ee88a"
        readonly property color mid: "#f2f23a"
        readonly property color high: "#ff5a1f"
        readonly property color track: Qt.rgba(1, 1, 1, 0.16)

        readonly property int showDuration: 420
        readonly property int hideDuration: 300
        readonly property int bubbleFade: 140
    }

    // Redimensionar ventanas flotantes desde las esquinas (modules/resize),
    // como en macOS Tahoe: al acercar el cursor a una esquina sale un arco
    // blanco que la abraza, y arrastrarlo cambia el tamaño.
    //
    // Va en píxeles de Hyprland, sin escalar con la pantalla: el arco sigue
    // la curva que dibuja Hyprland, no una de la shell.
    readonly property QtObject resize: QtObject {
        // El redondeo de las ventanas. El MISMO que decoration.rounding en
        // hypr/theme/config/look_feel.lua: si cambias uno, cambia el otro.
        readonly property int windowRounding: 10

        readonly property int gap: 4          // del arco a la orilla de la ventana
        readonly property int reach: 18       // cuánto sigue el arco por cada orilla
        readonly property real stroke: 4      // su grosor
        readonly property real strokeDragging: 5

        // La zona que agarra el cursor, centrada en la esquina: un poco por
        // fuera de la ventana y un poco por dentro.
        readonly property int grabOutside: 12
        readonly property int grabInside: 16

        // Lo más chica que la dejas (las apps pueden pedir más).
        readonly property int minWidth: 220
        readonly property int minHeight: 140

        readonly property color color: "white"
        readonly property int fadeDuration: 160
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

        // El color del cuadrito de cada sección (SymbolTile), los de Ajustes del
        // Sistema de macOS. No cambian con el modo: en macOS tampoco.
        readonly property var tiles: ({
            blue: "#0a84ff",
            gray: "#8e8e93",
            graphite: "#636366",
            black: "#1c1c1e",
            green: "#30b94d",
            battery: "#30d158",
            red: "#ff3b30",
            pink: "#ff2d55",
            indigo: "#5e5ce6",
            orange: "#ff9f0a",
            yellow: "#ffcc00",
            purple: "#bf5af2",
            teal: "#40c8e0",
            brown: "#a2845e"
        })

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
        // Casi todos son SF Symbols de la fuente propia (Theme.font.icon =
        // "SFShellSymbols"), hechos de los SVG reales de Apple. Cada \uXXXX es un
        // carácter del área de uso privado; el comentario dice qué SF Symbol es.
        // El logo de Arch NO lo tiene Apple: sigue en Nerd Font. Y Bluetooth
        // tampoco (marca registrada): esos dos vienen de lucide, fusionados en la
        // misma fuente para no tener que cambiar de familia.
        readonly property var arch: ({
            icon: "\udb82\udcc7",   // nf-md-arch (U+F08C7), como par sustituto
            ink: 17,
            family: root.font.iconNerd
        })

        // Logos de los CLI de IA (no son de SF Symbols; los inyecta
        // fonts/tools/brandicons.py). El de ChatGPT está dibujado a mano
        // (OpenAI no está en simple-icons).
        readonly property string aiClaude: "\uf300"
        readonly property string aiChatGpt: "\uf301"
        readonly property string aiGemini: "\uf302"
        readonly property string aiPerplexity: "\uf303"
        readonly property string anthropic: "\uf304"
        readonly property string claudeCode: "\uf305"

        readonly property string squirrel: "\ue966"          // SF: hare.fill
        readonly property string search: "\ue900"          // SF: magnifyingglass
        readonly property string calendar: "\ue901"          // SF: calendar
        readonly property string controlCenter: "\ue902"          // SF: switch.2
        readonly property string lock: "\ue903"          // SF: lock
        readonly property string chevronLeft: "\ue904"          // SF: chevron.left
        readonly property string chevronRight: "\ue905"          // SF: chevron.right
        readonly property string mic: "\ue906"          // SF: microphone
        readonly property string micOff: "\ue907"          // SF: microphone.slash
        readonly property string sunDim: "\ue908"          // SF: sun.min
        readonly property string sun: "\ue909"          // SF: sun.max
        readonly property string moon: "\ue90a"          // SF: moon
        readonly property string darkMode: "\ue90b"          // SF: circle.lefthalf.filled
        readonly property string screenshot: "\ue90d"          // SF: camera.viewfinder
        readonly property string colorPicker: "\ue90e"          // SF: eyedropper.halffull
        readonly property string audioOutput: "\ue90f"          // SF: speaker.wave.2.fill
        readonly property string music: "\ue910"          // SF: music.note
        readonly property string settings: "\ue911"          // SF: gearshape
        readonly property string bell: "\ue912"          // SF: bell
        readonly property string monitor: "\ue913"          // SF: display
        readonly property string panelTop: "\ue914"          // SF: menubar.rectangle
        readonly property string island: "\ue915"          // SF: capsule
        readonly property string info: "\ue916"          // SF: info.circle
        readonly property string check: "\ue917"          // SF: checkmark
        readonly property string more: "\ue918"          // SF: ellipsis
        readonly property string spinner: "\ue919"          // SF: progress.indicator
        // El de Ethernet de Ajustes del Sistema de macOS (un monitor con su
        // cable y la clavija). SF Symbols no lo trae: es propio, dibujado en
        // fonts/tools/custom-icons.json.
        readonly property string ethernet: "\uf306"          // propio: ethernet.display
        readonly property string globe: "\ue91b"          // SF: globe
        readonly property string laptop: "\ue91c"          // SF: laptopcomputer
        readonly property string softwareUpdate: "\ue91d"          // SF: arrow.clockwise
        readonly property string upToDate: "\ue91e"          // SF: checkmark.circle
        readonly property string gitBranch: "\ue91f"          // SF: arrow.trianglehead.branch
        readonly property string upDown: "\ue921"          // SF: chevron.up.chevron.down
        readonly property string xMark: "\ue922"          // SF: xmark
        readonly property string minus: "\ue923"          // SF: minus
        readonly property string plus: "\ue924"          // SF: plus
        readonly property string clearField: "\ue925"          // SF: xmark.circle.fill
        readonly property string trash: "\ue926"          // SF: trash
        readonly property string history: "\ue927"          // SF: clock.arrow.trianglehead.counterclockwise.rotate.90
        readonly property string warmth: "\ue928"          // SF: thermometer.sun.fill
        readonly property string phoneCall: "\ue929"          // SF: phone.fill
        readonly property string scanning: "\ue92a"          // SF: antenna.radiowaves.left.and.right
        readonly property string cpu: "\ue92b"          // SF: cpu
        readonly property string memory: "\ue92c"          // SF: memorychip
        readonly property string gpu: "\ue92d"          // SF: cpu.fill
        readonly property string clock: "\ue92e"          // SF: clock
        readonly property string user: "\ue92f"          // SF: person.crop.circle
        readonly property string users: "\uf04a"         // SF: person.2.fill
        readonly property string monitorCheck: "\ue930"          // SF: checkmark.rectangle
        readonly property string monitorOff: "\ue931"          // SF: rectangle.slash
        readonly property string rotate: "\ue91d"          // SF: arrow.clockwise
        readonly property string mirror: "\ue932"          // SF: rectangle.on.rectangle
        readonly property string resolution: "\ue933"          // SF: aspectratio
        readonly property string vrr: "\ue934"          // SF: bolt

        // Añadidos a la fuente desde el .fig de SF Symbols (U+E96E..E972).
        readonly property string airplaneMode: "\ue96e"       // SF: airplane
        readonly property string focus: "\ue96f"              // SF: moon.fill (Concentración)
        readonly property string home: "\ue970"               // SF: house.fill
        readonly property string voiceMemo: "\ue971"          // SF: waveform
        readonly property string vpn: "\ue972"                // SF: lock.shield.fill
        // Siri y atajos no tienen un SF Symbol propio: reutilizan glifos que ya
        // están en la fuente (sparkles y command).
        readonly property string siri: "\ue942"               // SF: sparkles
        readonly property string shortcuts: "\ue936"          // SF: command
        // Tus AirPods: en la barra, en Bluetooth y Sonido, en Ajustes y en la isla.
        readonly property string airpodsPro: "\uea8b"         // SF: airpodspro

        // Ajustes › General: Almacenamiento, Fecha y hora, Idioma y región.
        readonly property string internalDrive: "\ueed8"      // SF: internaldrive
        readonly property string externalDrive: "\uedb3"      // SF: externaldrive

        // Las unidades en las notificaciones: Nautilus (y otras) mandan el
        // ícono del disco por su nombre de freedesktop ("drive-harddisk-usb"),
        // que la shell no tiene. NotificationTypes lo cambia por uno de estos.
        readonly property var drives: ({
            external: "\uedbe",  // SF: externaldrive.fill (USB, disco externo)
            internal: "\ueed9",  // SF: internaldrive.fill (disco interno)
            card: "\uf162",      // SF: sdcard.fill (tarjeta de memoria)
            optical: "\uf015",   // SF: opticaldiscdrive.fill (CD, DVD)
            eject: "\ued8d"      // SF: eject.fill
        })
        readonly property string location: "\uef64"           // SF: location
        readonly property string arrowUp: "\ueb2f"            // SF: arrow.up
        readonly property var storage: ({
            documents: "\ued5d",  // SF: doc
            photos: "\ue94e",     // SF: photo
            music: "\ue910",      // SF: music.note
            videos: "\uedf2",     // SF: film
            games: "\ue965",      // SF: gamecontroller.fill
            developer: "\uee6e",  // SF: hammer
            cache: "\uecdd",      // SF: clock.arrow.circlepath
            trash: "\ue926",      // SF: trash
            other: "\ue94b",      // SF: folder
            apps: "\ue939",       // SF: square.grid.2x2
            packages: "\uf17b",   // SF: shippingbox
            system: "\uee38"      // SF: gearshape.2
        })

        readonly property var airpods: ({
            off: "\ue940",  // SF: circle.slash
            transparency: "\ue941",  // SF: ear
            adaptive: "\ue942",  // SF: sparkles
            anc: "\ue943",  // SF: ear.fill
            conversation: "\ue944",  // SF: person.wave.2
            appleMode: "\ue945"   // SF: apple.logo
        })

        readonly property string functionKeys: "\ue935"          // SF: fn
        readonly property string command: "\ue936"          // SF: command
        readonly property string swapKeys: "\ue937"          // SF: arrow.left.arrow.right
        readonly property string languages: "\ue938"          // SF: character.bubble
        readonly property string launchpad: "\ue939"          // SF: square.grid.2x2
        readonly property string warning: "\ue93a"          // SF: exclamationmark.triangle

        readonly property var batteryLevel: ({
            full: "\ue946",  // SF: battery.100percent
            medium: "\ue947",  // SF: battery.50percent
            low: "\ue948",  // SF: battery.25percent
            charging: "\ue949",  // SF: battery.100percent.bolt
            warning: "\ue94a"   // SF: battery.0percent
        })

        readonly property var launcher: ({
            all: "\ue900",  // SF: magnifyingglass
            apps: "\ue939",  // SF: square.grid.2x2
            files: "\ue94b",  // SF: folder
            clipboard: "\ue94c",  // SF: clipboard
            file: "\ue94d",  // SF: document
            image: "\ue94e",  // SF: photo
            text: "\ue94f",  // SF: text.document
            web: "\ue91b",  // SF: globe
            link: "\ue950",  // SF: link
            command: "\ue951",  // SF: apple.terminal
            code: "\ue952",  // SF: chevron.left.forwardslash.chevron.right
            enter: "\ue953"   // SF: return.left
        })

        // El panel del portapapeles: el botón de copiar de cada fila y el
        // menú del clic derecho (los nombres son los `icon` de
        // SearchClipboard.actionsFor).
        readonly property var clipboard: ({
            panel: "\ue94c",  // SF: clipboard
            copy: "\ued69",  // SF: doc.on.doc
            copied: "\ue917",  // SF: checkmark
            paste: "\ueb25",  // SF: arrow.turn.down.left
            browser: "\ueb66",  // SF: arrow.up.right.square
            open: "\ueb50",  // SF: arrow.up.forward.app
            reveal: "\ue94b",  // SF: folder
            share: "\uf029",  // SF: paperplane
            remove: "\ue926",  // SF: trash
            settings: "\ue911",  // SF: gearshape
            pause: "\uf02e"   // SF: pause.circle
        })

        readonly property string send: "\ue93b"          // SF: paperplane.fill
        readonly property string sending: "\ue919"          // SF: progress.indicator

        readonly property var call: ({
            phone: "\ue929",  // SF: phone.fill
            speaker: "\ue90f",  // SF: speaker.wave.2.fill
            mic: "\ue954",  // SF: microphone.fill
            micOff: "\ue955",  // SF: microphone.slash.fill
            more: "\ue918"   // SF: ellipsis
        })

        readonly property string forceQuit: "\ue93c"          // SF: xmark.circle
        readonly property string restart: "\ue93d"          // SF: arrow.counterclockwise
        readonly property string power: "\ue93e"          // SF: power
        readonly property string logout: "\ue93f"          // SF: rectangle.portrait.and.arrow.right

        // Menú de la app (AppMenu): glifos que ya estaban, con su nombre.
        readonly property string openFiles: "\ue920"      // SF: document.on.document
        readonly property string pause: "\ue957"          // SF: pause.fill
        readonly property string play: "\ue956"           // SF: play.fill

        // El transporte del reproductor: la isla y el tile "Ahora suena" del
        // Centro de control usan los mismos (◀◀ ▶ ▶▶), como en macOS.
        readonly property var transport: ({
            play: "\ue956",  // SF: play.fill
            pause: "\ue957",  // SF: pause.fill
            previous: "\ue958",  // SF: backward.fill
            next: "\ue959"   // SF: forward.fill
        })

        // La letra en la isla: el botón de Apple Music (bocadillo con
        // comillas), relleno cuando la letra está a la vista.
        readonly property string lyrics: "\uf0f3"      // SF: quote.bubble
        readonly property string lyricsOn: "\uf0f4"    // SF: quote.bubble.fill

        readonly property var cover: ({
            music: "\ue910",  // SF: music.note
            video: "\ue95a"   // SF: play.tv
        })

        readonly property var volume: ({
            muted: "\ue95b",  // SF: speaker.slash.fill
            low: "\ue95c",  // SF: speaker.wave.1.fill
            medium: "\ue90f",  // SF: speaker.wave.2.fill
            high: "\ue95d"   // SF: speaker.wave.3.fill
        })

        // SF tiene un solo símbolo de Wi-Fi (no uno por barra de señal): lleno
        // con red, tachado si el radio está apagado.
        readonly property var wifi: ({
            high: "\ue95e",  // SF: wifi
            medium: "\ue95e",  // SF: wifi
            low: "\ue95e",  // SF: wifi
            none: "\ue95e",  // SF: wifi
            off: "\ue95f",   // SF: wifi.slash
            alert: "\uf282"  // SF: wifi.exclamationmark
        })

        readonly property var bluetooth: ({
            on: "\ue967",  // bluetooth (lucide)
            off: "\ue968"   // bluetooth-off (lucide)
        })

        readonly property var device: ({
            speaker: "\ue960",  // SF: hifispeaker.fill
            headphones: "\ue961",  // SF: headphones
            display: "\ue913",  // SF: display
            phone: "\ue962",  // SF: iphone
            keyboard: "\ue963",  // SF: keyboard
            mouse: "\ue964",  // SF: computermouse
            gamepad: "\ue965",  // SF: gamecontroller.fill
            laptop: "\ue91c",  // SF: laptopcomputer
            bluetooth: "\ue967"   // SF: bluetooth (lucide)
        })

        // Taildrop (el AirDrop por Tailscale). Casi todo reutiliza glifos de
        // arriba; los propios —el radar de AirDrop, recibir, iPad, escritorio y
        // TV— se añadieron a la fuente (U+E969..E96D).
        readonly property var taildrop: ({
            icon: "\ue969",      // SF: shareplay (persona entre arcos, tipo AirDrop)
            send: "\ue93b",      // SF: paperplane.fill
            received: "\ue96a",  // SF: square.and.arrow.down
            folder: "\ue94b",    // SF: folder
            file: "\ue94d",      // SF: document
            files: "\ue920",     // SF: document.on.document
            done: "\ue917",      // SF: checkmark
            failed: "\ue93a",    // SF: exclamationmark.triangle
            cancel: "\ue922",    // SF: xmark
            device: {
                phone: "\ue962",     // SF: iphone
                tablet: "\ue96b",    // SF: ipad
                laptop: "\ue91c",    // SF: laptopcomputer
                desktop: "\ue96c",   // SF: desktopcomputer
                tv: "\ue96d"         // SF: tv
            }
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

        // ── La letra en la isla desplegada (LyricsView) ──────────
        // Para afinarla a mano. La letra espera a que la isla termine de
        // crecer (openDuration, arriba) y luego `lyricsGap` más; después
        // cada verso aparece en `lyricsEnter`, los de abajo `lyricsStagger`
        // más tarde cada uno (el escalonado), subiendo `lyricsRise` px.
        readonly property int lyricsGap: 10         // ms tras crecer la isla
        readonly property int lyricsEnter: 300      // ms que tarda cada verso
        readonly property int lyricsStagger: 55     // ms de más por verso hacia abajo
        readonly property int lyricsRise: 10        // px que sube al aparecer
        readonly property int lyricsBlurDelay: 450  // ms tras entrar, para difuminar
    }
}
