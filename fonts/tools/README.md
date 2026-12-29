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

## Logos de marca (Claude, ChatGPT, Gemini, Perplexity…)

SF Symbols no trae logos de otras empresas, así que estos no salen del `.fig`.
Viven en `brand-icons.json` (trazo SVG de 24x24) y los mete `brandicons.py`:

```sh
python3 brandicons.py ../sf-symbols.ttf brand-icons.json
```

Córrelo DESPUÉS de `figfont.py` (una reconstrucción desde cero vuelve a
necesitarlo). Codepoints en el bloque `F30x`. Los trazos de Claude, Gemini,
Perplexity, Anthropic y Claude Code son de [simple-icons](https://simpleicons.org)
(CC0); el de ChatGPT está dibujado a mano, porque OpenAI no está en ese set
(pidió que lo quitaran). Para cambiarlo por el oficial, reemplaza su `path` en
`brand-icons.json` por el del SVG de OpenAI (mismo lienzo de 24x24) y regenera.

Son marcas de sus dueños; van aquí solo para identificar cada CLI en tu propia
shell.

## Iconos propios (ni SF ni marcas)

Los que hacen falta y SF Symbols no trae, dibujados a mano. Viven en
`custom-icons.json`, con el mismo formato que los logos (trazo SVG de 24x24) y
un `box` por icono (los de línea van más grandes que los logos macizos, para
que pesen como un SF). Los mete el mismo script:

```sh
python3 brandicons.py ../sf-symbols.ttf custom-icons.json
```

| Codepoint | Nombre | Qué es |
|---|---|---|
| `F306` | `ethernet.display` | Ethernet, como en Ajustes del Sistema de macOS: monitor, cable y clavija RJ45 |

## El archivo .fig

No está en el repo (pesa ~2 MB y son recursos de Apple). Guarda tu
`SF_Symbols_Community.fig` aquí, junto a `figfont.py`, cuando necesites correrlo.

## El tamaño de los glifos

`figfont.py` escala cada glifo con un factor global (`S`, `TY`, `LSB` en el
archivo) deducido comparando los iconos que estaban en la fuente Y en el `.fig`:
clava el tamaño con ~3 % de error. Si cambias la fuente base, recalcula ese
ajuste.
