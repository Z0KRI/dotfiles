#!/usr/bin/env python3
"""Mete los logos de marca (Claude, ChatGPT, Gemini, Perplexity…) en la fuente.

SF Symbols no trae logos de otras empresas, así que estos glifos no salen del
.fig como los demás: se dibujan aparte. Los trazos viven en `brand-icons.json`
(SVG en un lienzo de 24x24, el formato de simple-icons). Este script los
convierte en glifos del tamaño del resto y los agrega a la fuente.

    python3 brandicons.py ../sf-symbols.ttf brand-icons.json
    python3 brandicons.py ../sf-symbols.ttf custom-icons.json

El segundo mete los iconos propios (ni SF ni marcas, como el de Ethernet):
mismo formato, y cada uno puede traer su cuadro ("box").

Se corre DESPUÉS de figfont.py (que arma la fuente desde el .fig): figfont solo
agrega SF Symbols, y una reconstrucción desde cero vuelve a necesitar este paso.
Idempotente: si un glifo ya está, lo reemplaza.

Necesita fonttools (pip install fonttools).
"""

import json
import sys

from fontTools.misc.transform import Transform
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont

# El lado del cuadro donde cabe el logo, en unidades de la fuente (em = 1000).
# Los SF rellenos miden ~900; los logos, al ser macizos, pesan más, así que un
# poco más chicos para que no se vean más gordos que un icono de línea.
BOX = 800
EM = 1000
CENTER = EM / 2          # el logo se centra en el em, y el avance es el em
ADVANCE = EM
MAX_ERR = 1.0            # error al pasar curvas cúbicas a cuadráticas (TrueType)
VIEWBOX = 24.0


def glyph_from_svg(font, path, box=BOX):
    """Un glifo TrueType a partir de un trazo SVG de 24x24 (y hacia abajo),
    escalado al cuadro y centrado en el em (y hacia arriba)."""
    scale = box / VIEWBOX
    # x' = scale*x + (CENTER - scale*12); y' = -scale*y + (CENTER + scale*12)
    transform = Transform(scale, 0, 0, -scale,
                          CENTER - scale * 12, CENTER + scale * 12)

    ttpen = TTGlyphPen(None)
    parse_path(path, TransformPen(Cu2QuPen(ttpen, MAX_ERR), transform))
    return ttpen.glyph()


def add_glyph(font, name, codepoint, glyph):
    glyf = font["glyf"]
    glyph.recalcBounds(glyf)

    if name not in font.getGlyphOrder():
        order = font.getGlyphOrder() + [name]
        font.setGlyphOrder(order)
        font["maxp"].numGlyphs = len(order)

    glyf[name] = glyph
    font["hmtx"][name] = (ADVANCE, glyph.xMin if glyph.numberOfContours else 0)

    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[codepoint] = name


def main():
    if len(sys.argv) != 3:
        sys.exit("uso: brandicons.py <fuente.ttf> <brand-icons.json>")
    font_path, data_path = sys.argv[1], sys.argv[2]

    font = TTFont(font_path)
    icons = json.load(open(data_path))["icons"]

    # Forzar la lectura de estas tablas AHORA, con el número de glifos aún
    # original: si se tocan los glifos antes, su tamaño esperado ya no cuadra
    # con los bytes en disco y la lectura falla.
    for tag in ("glyf", "hmtx", "cmap", "maxp", "hhea"):
        font[tag]

    for icon in icons:
        codepoint = int(icon["cp"], 16)
        # Cada icono puede traer su cuadro ("box"): los de línea de
        # custom-icons.json van más grandes que los logos macizos.
        glyph = glyph_from_svg(font, icon["path"], icon.get("box", BOX))
        add_glyph(font, icon["sf"], codepoint, glyph)
        print(f"  {icon['cp']}  {icon['sf']}")

    font.save(font_path)
    print(f"{len(icons)} glifos agregados a {font_path}")


if __name__ == "__main__":
    main()
