-- ~/.config/hypr/theme/config/glass.lua
--
-- Liquid glass EN VIVO para la shell, con el plugin hyprglass.
-- Ref: https://github.com/hyprnux/hyprglass
--
-- Por qué un plugin: una ventana de Wayland no puede ver lo que tiene
-- detrás. Sin el plugin, la shell toma UNA foto de la pantalla al abrir el
-- Centro de control o el portapapeles y dobla esa foto
-- (atoms/LiquidGlass.qml); se ve bien,
-- pero no se mueve. El vidrio en vivo solo lo puede dibujar el compositor,
-- que es quien sí ve todo. La shell detecta el plugin sola
-- (data/hyprland/HyprglassRepository.qml) y en ese caso deja el cajón
-- semitransparente para que Hyprland ponga el vidrio debajo.
--
-- Lo instala ./install.sh (desde dentro de Hyprland): paquetes, compilar y
-- cargar. Y ./install.sh --check avisa si dejó de cargar. A mano es así (una
-- vez; compila contra tu versión de Hyprland). En Arch, hyprpm ya no viene
-- con hyprland: es su propio paquete, y para compilar plugins pide sus
-- herramientas:
--   sudo pacman -S --needed hyprpm base-devel git cmake meson cpio glaze hyprland-protocols
--   hyprpm update
--   hyprpm add https://github.com/hyprnux/hyprglass
--   hyprpm enable hyprglass
-- Si hyprpm no reconoce tu versión, usa la rama estable:
--   hyprpm add https://github.com/hyprnux/hyprglass origin/hyprland-0.56
-- Cada vez que pacman actualiza Hyprland, el plugin deja de cargar hasta que
-- lo recompilas: hyprpm update && hyprpm reload -n
--
-- Errores de esta config: hyprctl configerrors
--
-- Encendido o apagado: Ajustes › Apariencia › Liquid Glass. Apagado, la
-- shell escribe hosts/glass.lua (que se carga después de este archivo) y las
-- capas se quedan sin vidrio; ./install.sh lo deja así en equipos modestos.
--
-- Todo va dentro de la guarda: sin el plugin cargado, este archivo no hace
-- nada (y no truena).

if not (hl.plugin and hl.plugin.hyprglass) then
    return
end

local hg = hl.plugin.hyprglass

hg.config({
    -- Solo la shell: las ventanas se quedan como están. Las capas tienen
    -- su propio interruptor.
    enabled = false,
    layers = { enabled = true },
})

-- El vidrio de la shell. Como lo corrigió Apple (referencia: el panel de
-- Siri de macOS): ESCARCHADO, oscuro y vivo, no transparente con lente.
--   - Mucho desenfoque (blur_strength 1.5 = 18 px, en 3 pasadas): lo de
--     atrás queda en manchas de color y el texto del cajón se lee siempre.
--   - Sin lente ni prisma en la orilla (refraction, aberration y edge_height
--     en 0): era lo que hacía ruido al leer.
--   - Colores vivos: el tema oscuro de hyprglass los apaga (brillo 0.82,
--     saturación 0.8, adaptive_dim 0.4); aquí van más saturados, con algo de
--     viveza (vibrancy), como la referencia.
--   - Sin brillos ni tinte (fresnel, specular, bevel, tint en 0): nada de
--     filos blancos; el oscuro lo pone la shell con su degradado de negro
--     (Theme.glass: baja parejo de arriba abajo y nunca llega a cero).
hg.preset("z0", {
    inherits = "clear",
    blur_strength = 1.5,
    refraction_strength = 0.0,
    chromatic_aberration = 0.0,
    edge_height = 0,
    edge_thickness_px = 0,
    fresnel_strength = 0.0,
    specular_strength = 0.0,
    bevel_strength = 0.0,
    tint_color = 0x00000000,
    dark = {
        brightness = 1.0,
        contrast = 1.0,
        saturation = 1.5,
        vibrancy = 0.35,
        adaptive_dim = 0.0,
    },
})

-- El marco. Es una sola capa: la franja, las pestañas y los cajones. Todo
-- es negro opaco salvo los cajones de las pestañas, que se aclaran hacia
-- abajo, y el del menú de Arch, que se aclara hacia la derecha; el vidrio
-- queda debajo y solo se ve ahí. `contour` sigue la forma
-- del cajón; el umbral deja fuera el hueco transparente del marco.
hg.layer("z0-frame", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})

-- El portapapeles. Es su propia capa (se queda con el teclado), encima del
-- marco: negro pegado al marco abajo y se aclara hacia arriba. Mismo vidrio
-- y mismo umbral; la capa cubre toda la pantalla, pero es transparente
-- fuera del cajón y el umbral la deja fuera.
hg.layer("z0-clipboard", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})

-- Spotlight: lo mismo que el portapapeles, al centro del borde de abajo.
hg.layer("z0-launcher", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})

-- La isla. Plegada es negra opaca (el vidrio queda debajo y no se ve);
-- solo desplegada se aclara hacia abajo y deja ver el vidrio. La ventana
-- mide lo justo para la isla desplegada y es transparente alrededor: el
-- umbral deja eso fuera.
hg.layer("z0-island", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})

-- Mission Control y el selector de fondos: lo mismo, al centro de abajo.
-- Mission Control además oscurece TODA la pantalla en su misma capa (un
-- negro al 28 %, Theme.frame.missionDim). Con el umbral de 0.02 eso contaría
-- como cajón y la pantalla entera se volvería vidrio; con 0.32 lo
-- oscurecido queda fuera y el cajón (que en su orilla de arriba suma su
-- negro al de atrás: ~0.44) entra. Si cambias missionDim, cambia esto.
hg.layer("z0-mission", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.32,
})

hg.layer("z0-wallpapers", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})

-- La tira de uso de IA y su globo (modules/usage), en la misma capa: la tira
-- es negra junto al marco y se aclara hacia la izquierda; el globo se aclara
-- hacia abajo. Alrededor es transparente y el umbral lo deja fuera.
hg.layer("z0-usage", {
    preset = "z0",
    mask_mode = "contour",
    mask_threshold = 0.02,
})
