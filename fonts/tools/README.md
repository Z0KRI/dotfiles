# sf-symbols.ttf — iconos de SF Symbols

`fonts/sf-symbols.ttf` lleva **todos** los SF Symbols del archivo de Figma de la
comunidad (~2476 símbolos), hechos fuente. Se sacaron directo del `.fig` con
`figfont.py`, sin necesidad de una Mac ni de la app de SF Symbols.

## Buscar un icono

- `reference.html`: ábrelo en el navegador (usa la fuente de al lado). Busca por
  nombre y haz clic en uno para copiar su código `\ueXXX`.
- `glyphmap.json`: el mapa `nombre → codepoint` (sin el `\u`), para scripts.

Para usar uno en la shell, en `quickshell/core/theme/Theme.qml` (dentro de
`systemIcons`) agrégalo con su codepoint:

```qml
readonly property string miIcono: "\ue9xx"   // SF: nombre.del.simbolo
```

Los que ya se usan tienen nombre propio ahí (search, wifi, battery, home,
focus, vpn, siri = sparkles, shortcuts = command, …).

## Reconstruir la fuente

`manifest.json` tiene la lista completa de lo que se añade sobre la fuente base
(codepoint + nombre SF). Para regenerarla desde cero:

```sh
# partir de la fuente base (la de la rama main, con los 110 primeros)
python3 figfont.py SF_Symbols_Community.fig ../sf-symbols.ttf manifest.json
```

Solo añade los codepoints que falten; no toca los que ya están. Necesita
`fonttools` (`pip install fonttools`).

## Añadir o cambiar iconos

Edita `manifest.json` (o solo corre el script si ya está), regenera, y vuelve a
generar `glyphmap.json`/`reference.html` si quieres el buscador al día.

## El archivo .fig

No está en el repo (pesa ~2 MB y son recursos de Apple). Guarda tu
`SF_Symbols_Community.fig` aquí, junto a `figfont.py`, cuando necesites correrlo.

## El tamaño de los glifos

`figfont.py` escala cada glifo con un factor global (`S`, `TY`, `LSB` en el
archivo) deducido comparando los iconos que estaban en la fuente Y en el `.fig`:
clava el tamaño con ~3 % de error. Si cambias la fuente base, recalcula ese
ajuste.
