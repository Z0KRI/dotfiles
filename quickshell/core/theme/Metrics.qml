// Las medidas de la shell para UNA pantalla: las de Theme, escaladas según el
// breakpoint de esa pantalla. Es el equivalente a cambiar el `rem` con media
// queries en Tailwind: Theme guarda los valores de diseño (pensados para
// 1920 px de ancho, el breakpoint 3xl) y aquí salen ya ajustados.
//
// No lo crees a mano: pídelo a Theme.metrics(ancho), que guarda uno por
// breakpoint y te devuelve siempre el mismo objeto. Cada componente lo tiene
// en su raíz como `ui`, leyendo el ancho de SU pantalla:
//
//     readonly property Metrics ui: Theme.metrics(Screen.width)

//
// y lo usa así:
//
//     width: root.ui.px(148)                  // un número de diseño, escalado
//     font.pixelSize: root.ui.text(13)        // un tamaño de texto
//     radius: root.ui.frame.cardRadius        // un token del tema, escalado
//     spacing: root.ui.at({ base: 8, "3xl": 12 })  // un valor por breakpoint
//
// Colores, duraciones y glifos no cambian con la pantalla: esos se siguen
// leyendo de Theme directamente.

import QtQuick

QtObject {
    id: root

    // El breakpoint para el que se calcularon estas medidas: "base", "sm",
    // "md", "lg", "xl", "2xl", "3xl" o "4xl". Lo pone Theme.metrics().
    property string breakpoint: "3xl"

    // Un valor según el breakpoint, como las clases de Tailwind: se lee de
    // menor a mayor y gana el último que ya aplica ("mobile first"). Las
    // claves que falten heredan de la anterior.
    //     at({ base: 8, xl: 10, "3xl": 12 })
    //     → 8 en lg y menores, 10 en xl y 2xl, 12 en 3xl y 4xl
    function at(values: var): var {
        const order = Theme.breakpointOrder;
        const upto = order.indexOf(root.breakpoint);
        let value = values.base;
        for (let i = 0; i <= upto; ++i) {
            if (values[order[i]] !== undefined)
                value = values[order[i]];
        }
        return value;
    }

    // Cuánto se escalan las cajas (alto, ancho, radios, aire) y el texto.
    // El texto se encoge menos que las cajas: en una laptop de 1366 la barra
    // tiene que caber, pero las letras se tienen que seguir leyendo.
    readonly property real scale: root.at({ base: 0.8, xl: 0.75, "2xl": 0.9375, "3xl": 1, "4xl": 1.125 })
    readonly property real textScale: root.at({ base: 0.8, xl: 0.85, "2xl": 0.96, "3xl": 1, "4xl": 1.1 })

    // Un número de diseño (px a 1920) llevado a esta pantalla. Redondea a
    // píxel entero para que bordes y curvas no salgan borrosos. 0 y 1 se
    // quedan igual: un borde de 1 px es de 1 px en cualquier pantalla.
    function px(value: real): int {
        if (Math.abs(value) <= 1)
            return value;
        return Math.round(value * root.scale);
    }

    // Lo mismo para tamaños de letra, con su propia escala y un mínimo de 9.
    function text(value: real): int {
        return Math.max(9, Math.round(value * root.textScale));
    }

    // ── tokens del tema, ya escalados ─────────────────────────────
    // Mismos nombres y grupos que en Theme: Theme.frame.wing → ui.frame.wing.
    // Los que se calculan a partir de otros (barHeight, itemSize, deckHeight)
    // se calculan aquí con los valores ya escalados, para que las sumas
    // cuadren al píxel.

    readonly property QtObject spacing: QtObject {
        readonly property int xs: root.px(Theme.spacing.xs)
        readonly property int sm: root.px(Theme.spacing.sm)
        readonly property int md: root.px(Theme.spacing.md)
        readonly property int lg: root.px(Theme.spacing.lg)
    }

    readonly property QtObject font: QtObject {
        readonly property int small: root.text(Theme.font.small)
        readonly property int normal: root.text(Theme.font.normal)
        readonly property int large: root.text(Theme.font.large)
    }

    readonly property QtObject glass: QtObject {
        readonly property int padding: root.px(Theme.glass.padding)
        readonly property int itemPadding: root.px(Theme.glass.itemPadding)
        readonly property int itemSpacing: root.px(Theme.glass.itemSpacing)
        readonly property int barText: root.text(Theme.glass.barText)
        readonly property int barHeight: root.island.closedHeight
        readonly property int itemSize: root.glass.barHeight - root.glass.padding * 2
        readonly property int panelRadius: root.px(Theme.glass.panelRadius)
        readonly property int tileRadius: root.px(Theme.glass.tileRadius)
    }

    readonly property QtObject frame: QtObject {
        readonly property int thickness: root.px(Theme.frame.thickness)
        readonly property int screenRadius: root.px(Theme.frame.screenRadius)
        readonly property int wing: root.px(Theme.frame.wing)
        readonly property int corner: root.px(Theme.frame.corner)
        readonly property int tabPadding: root.px(Theme.frame.tabPadding)
        readonly property int drawerWing: root.px(Theme.frame.drawerWing)
        readonly property int drawerCorner: root.glass.panelRadius
        readonly property int drawerMaxList: root.px(Theme.frame.drawerMaxList)
        readonly property int menuCorner: root.px(Theme.frame.menuCorner)
        readonly property int notificationsWidth: root.px(Theme.frame.notificationsWidth)
        readonly property int bottomCorner: root.px(Theme.frame.bottomCorner)
        readonly property int overlap: Theme.frame.overlap   // costura: no se escala
        readonly property int spotlightClosedWidth: root.px(Theme.frame.spotlightClosedWidth)
        readonly property int spotlightWidth: root.px(Theme.frame.spotlightWidth)
        readonly property int spotlightMaxList: root.px(Theme.frame.spotlightMaxList)
        readonly property int shortcutsWidth: root.px(Theme.frame.shortcutsWidth)
        readonly property int shortcutsMaxList: root.px(Theme.frame.shortcutsMaxList)
        readonly property int clipboardWidth: root.px(Theme.frame.clipboardWidth)
        readonly property int clipboardHeight: root.px(Theme.frame.clipboardHeight)
        readonly property int deckClosedWidth: root.px(Theme.frame.deckClosedWidth)
        readonly property int cardWidth: root.px(Theme.frame.cardWidth)
        // El alto de las tarjetas no es el del lienzo (Theme, 300): es más
        // bajo, y baja más en pantallas chicas, donde el alto es lo que falta
        // (768 en una laptop). Primero el valor por breakpoint, luego la escala.
        readonly property int cardHeight: root.px(root.at({ base: 230, xl: 240, "2xl": 250, "3xl": 260, "4xl": 270 }))
        readonly property int cardRadius: root.px(Theme.frame.cardRadius)
        readonly property int cardGap: root.px(Theme.frame.cardGap)
        readonly property int cardLabel: root.px(Theme.frame.cardLabel)
        readonly property int deckSide: root.px(Theme.frame.deckSide)
        readonly property int deckEnd: root.px(Theme.frame.deckEnd)
        readonly property int deckHeight: root.frame.deckEnd * 2 + root.frame.cardHeight
                                          + root.px(10) + root.frame.cardLabel
        readonly property int inset: root.px(Theme.frame.inset)
        readonly property int revealStrip: Theme.frame.revealStrip   // la tira para destapar: no se escala
    }

    readonly property QtObject window: QtObject {
        readonly property int sidebarWidth: root.px(Theme.window.sidebarWidth)
        readonly property int toolbarHeight: root.px(Theme.window.toolbarHeight)
        readonly property int contentWidth: root.px(Theme.window.contentWidth)
        readonly property int radius: root.px(Theme.window.radius)
        readonly property int rowHeight: root.px(Theme.window.rowHeight)

        readonly property int fontBody: root.text(Theme.window.fontBody)
        readonly property int fontCaption: root.text(Theme.window.fontCaption)
        readonly property int fontTitle: root.text(Theme.window.fontTitle)
        readonly property int fontHero: root.text(Theme.window.fontHero)
    }

    readonly property QtObject island: QtObject {
        readonly property int minWidth: root.px(Theme.island.minWidth)
        readonly property int closedHeight: root.px(Theme.island.closedHeight)
        readonly property int openWidth: root.px(Theme.island.openWidth)
        readonly property int openHeight: root.px(Theme.island.openHeight)

        readonly property int closedTopRadius: root.px(Theme.island.closedTopRadius)
        readonly property int closedBottomRadius: root.px(Theme.island.closedBottomRadius)
        readonly property int openTopRadius: root.px(Theme.island.openTopRadius)
        readonly property int openBottomRadius: root.px(Theme.island.openBottomRadius)

        readonly property int artClosed: root.px(Theme.island.artClosed)
        readonly property int artClosedRadius: root.px(Theme.island.artClosedRadius)
        readonly property int artOpen: root.px(Theme.island.artOpen)
        readonly property int artOpenRadius: root.px(Theme.island.artOpenRadius)

        readonly property int openStart: root.px(Theme.island.openStart)
        readonly property int openEnd: root.px(Theme.island.openEnd)
        readonly property int openBottom: root.px(Theme.island.openBottom)
        readonly property int openGap: root.px(Theme.island.openGap)
        readonly property int openTitle: root.text(Theme.island.openTitle)
        readonly property int openSubtitle: root.text(Theme.island.openSubtitle)
        readonly property int openCaption: root.text(Theme.island.openCaption)

        readonly property int spacing: root.px(Theme.island.spacing)

        readonly property int peekEdge: root.px(Theme.island.peekEdge)
        readonly property int peekGlyph: root.px(Theme.island.peekGlyph)
        readonly property int peekGap: root.px(Theme.island.peekGap)
        readonly property int peekSplit: root.px(Theme.island.peekSplit)
        readonly property int peekIconGap: root.px(Theme.island.peekIconGap)
        readonly property int peekText: root.text(Theme.island.peekText)
        readonly property int peekMaxWidth: root.px(Theme.island.peekMaxWidth)

        readonly property int alertHeight: root.px(Theme.island.alertHeight)
        readonly property int alertRadius: root.px(Theme.island.alertRadius)
        readonly property int alertEdge: root.px(Theme.island.alertEdge)
        readonly property int alertTitle: root.text(Theme.island.alertTitle)
        readonly property int alertSubtitle: root.text(Theme.island.alertSubtitle)
        readonly property int meterWidth: root.px(Theme.island.meterWidth)
        readonly property int meterHeight: root.px(Theme.island.meterHeight)
        readonly property int meterNub: root.px(Theme.island.meterNub)
        readonly property int badgeWidth: root.px(Theme.island.badgeWidth)
        readonly property int badgeHeight: root.px(Theme.island.badgeHeight)

        readonly property int splitGap: root.px(Theme.island.splitGap)
        readonly property int compactWidth: root.px(Theme.island.compactWidth)
        readonly property int compactGlyph: root.px(Theme.island.compactGlyph)
    }

    // El logo de Arch se mide por lo que mide el dibujo (ver Icon.qml).
    readonly property int archInk: root.px(Theme.systemIcons.arch.ink)

    // ── los cajones de tarjetas (Mission Control, fondos) ──────────

    // Cuántas tarjetas se ven a la vez: el cajón mide eso SIEMPRE, tenga 2
    // escritorios o 20. Con más, la fila se desplaza de lado; con menos,
    // las tarjetas van centradas. Un valor por breakpoint, como en Tailwind.
    readonly property int deckCards: root.at({ base: 4, "2xl": 5, "4xl": 6 })

    // El ancho fijo del cajón: deckCards tarjetas, o las que quepan en la
    // pantalla si es más angosta que eso.
    function deckFixedWidth(screenWidth: real, margin: real): int {
        return root.deckWidth(Math.min(root.deckCards, root.deckFits(screenWidth, margin)));
    }

    // El ancho del cajón para `count` tarjetas: a su medida mientras sean
    // pocas, y nunca más que deckFixedWidth. Con más, la fila se desplaza.
    function deckWidthFor(count: int, screenWidth: real, margin: real): int {
        return root.deckWidth(Math.min(count, root.deckCards, root.deckFits(screenWidth, margin)));
    }

    // El ancho del cajón para `cards` tarjetas: las tarjetas, sus huecos y el
    // aire de los lados.
    function deckWidth(cards: int): int {
        const n = Math.max(1, cards);
        return n * root.frame.cardWidth + (n - 1) * root.frame.cardGap + root.frame.deckSide * 2;
    }

    // Cuántas tarjetas caben a lo ancho de una pantalla, dejando `margin`
    // (en px de diseño) a cada lado. Más que eso, el cajón se desplaza.
    function deckFits(screenWidth: real, margin: real): int {
        const room = screenWidth - root.px(margin) * 2 - root.frame.deckSide * 2 + root.frame.cardGap;
        return Math.max(1, Math.floor(room / (root.frame.cardWidth + root.frame.cardGap)));
    }
}
