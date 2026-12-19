// ÁTOMO: el cuadrito de color con un ícono blanco de Ajustes (el de la barra
// lateral de macOS). Golden Gate les devolvió el color: cada sección se
// reconoce de reojo por su tinte.
//
// El relieve es un degradado de arriba hacia abajo. Se aclara con Qt.tint y no
// con Qt.lighter: lighter multiplica, y un negro multiplicado sigue negro.

import QtQuick
import qs.core.theme

Rectangle {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string icon: ""
    property color tint: Theme.colors.accent
    property int size: root.ui.px(20)
    property string fontFamily: Theme.font.icon
    property real iconScale: 0.6

    // Blanco, salvo los logos que son un símbolo de color (AppGlyphs.ink).
    property color iconColor: "white"

    // Si se da, el icono REAL de la app (un PNG con forma de iOS, sus esquinas
    // ya recortadas). Entonces no hay cuadrito de color ni glifo: manda la
    // imagen, que trae su propio fondo y su propia forma.
    property string image: ""
    readonly property bool hasImage: root.image !== ""

    property Gradient tintGradient: Gradient {
        GradientStop { position: 0; color: Qt.tint(root.tint, Qt.rgba(1, 1, 1, 0.18)) }
        GradientStop { position: 1; color: root.tint }
    }

    implicitWidth: root.size
    implicitHeight: root.size
    radius: Math.round(root.size * 0.24)

    color: "transparent"
    gradient: root.hasImage ? null : root.tintGradient

    // Un filo claro en modo oscuro: un cuadrito negro sobre la barra lateral
    // oscura (Apariencia, Isla) si no, se perdería.
    border.width: root.hasImage ? 0 : 1
    border.color: Theme.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)

    Image {
        anchors.fill: parent
        visible: root.hasImage
        source: root.hasImage ? root.image : ""
        sourceSize.width: root.size * 2
        sourceSize.height: root.size * 2
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
    }

    // El glifo, del tamaño que cabe y centrado por su DIBUJO.
    //
    // Los SF Symbols no miden lo mismo a la misma letra: un engrane es casi
    // cuadrado, pero un teclado, una bocina con ondas o una cápsula son mucho
    // más anchos, y un iPhone es alto. Con un solo tamaño de letra esos se
    // salían del cuadrito. Así que se mide cada glifo (tightBoundingRect, a
    // 100 px) y se usa el tamaño de siempre (iconScale), salvo que el dibujo
    // no quepa en la caja: entonces se achica lo justo.
    //
    // Y se centra el dibujo, no la celda de la letra, en los dos sentidos:
    // cada glifo trae su propio aire arriba, abajo y a los lados.
    // (Con un iconScale más grande, la caja crece igual.)
    readonly property real boxWidth: root.size * 0.7 * root.iconScale / 0.6
    readonly property real boxHeight: root.size * 0.64 * root.iconScale / 0.6

    FontMetrics {
        id: probe
        font.family: root.fontFamily
        font.pixelSize: 100
    }

    readonly property rect ink100: root.icon !== "" ? probe.tightBoundingRect(root.icon) : Qt.rect(0, 0, 0, 0)

    readonly property int glyphSize: {
        const wanted = root.size * root.iconScale;
        if (root.ink100.width <= 0 || root.ink100.height <= 0)
            return Math.round(wanted);
        const fitWidth = root.boxWidth * 100 / root.ink100.width;
        const fitHeight = root.boxHeight * 100 / root.ink100.height;
        return Math.max(1, Math.round(Math.min(wanted, fitWidth, fitHeight)));
    }

    Text {
        id: glyph

        visible: !root.hasImage && root.icon !== ""
        text: root.icon
        color: root.iconColor
        font.family: root.fontFamily
        font.pixelSize: root.glyphSize

        FontMetrics {
            id: actual
            font: glyph.font
        }

        // El dibujo, medido con la fuente y el tamaño reales (incluida la de
        // respaldo), respecto a la línea base.
        readonly property rect ink: actual.tightBoundingRect(root.icon)

        x: Math.round(root.width / 2 - (glyph.ink.x + glyph.ink.width / 2))
        y: Math.round(root.height / 2 - glyph.baselineOffset - (glyph.ink.y + glyph.ink.height / 2))
    }
}
