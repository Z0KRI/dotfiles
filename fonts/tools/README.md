# Agregar iconos a sf-symbols.ttf

`fonts/sf-symbols.ttf` son SF Symbols reales hechos fuente. Para añadir más sin
una Mac, se leen directo del archivo de Figma de la comunidad "SF Symbols"
(2459 símbolos) con `figfont.py`.

## Cómo añadir un icono

1. Busca el nombre exacto del símbolo (p. ej. `house.fill`) en la app o la web
   de SF Symbols, o en el propio `.fig` abierto en Figma.
2. Agrégalo a `manifest.json` con el siguiente codepoint libre (van a partir de
   U+E96E; usa el que sigue al último):

   ```json
   { "cp": "E975", "sf": "nombre.del.simbolo", "key": "comoLoLlamas" }
   ```

3. Corre:

   ```sh
   python3 figfont.py SF_Symbols_Community.fig ../sf-symbols.ttf manifest.json
   ```

   Solo añade los que faltan; no toca los que ya están. Necesita `fonttools`
   (`pip install fonttools`).

4. Registra el nombre en `quickshell/core/theme/Theme.qml`, dentro de
   `systemIcons`, con su codepoint:

   ```qml
   readonly property string comoLoLlamas: "\ue975"   // SF: nombre.del.simbolo
   ```

5. `fc-cache -f` (o reiniciar sesión) y reiniciar `qs`.

## El archivo .fig

No está en el repo (pesa ~2 MB y son recursos de Apple). Guarda tu
`SF_Symbols_Community.fig` aquí, junto a `figfont.py`, cuando necesites correrlo.

## El tamaño

`figfont.py` escala cada glifo con un factor global (`S`, `TY`, `LSB` en el
archivo) que se dedujo comparando los iconos que están en la fuente Y en el
`.fig`: clava el tamaño de los existentes con ~3 % de error. Si algún día
cambias la fuente base, habría que recalcular ese ajuste.

## Siri y Atajos

No tienen un SF Symbol propio. No van en el manifest: reutilizan glifos que ya
están en la fuente (`sparkles` para Siri, `command` para Atajos), apuntados
desde `Theme.qml` (`siri`, `shortcuts`). Si quieres otros, añádelos al manifest
como cualquier icono.
