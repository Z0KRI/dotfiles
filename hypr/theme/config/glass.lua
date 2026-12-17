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
-- Instalarlo (una vez; compila contra tu versión de Hyprland). En Arch,
-- hyprpm ya no viene con hyprland: es su propio paquete, y para compilar
-- plugins pide sus herramientas:
--   sudo pacman -S --needed hyprpm base-devel git cmake meson cpio glaze hyprland-protocols
--   hyprpm update
--   hyprpm add https://github.com/hyprnux/hyprglass
--   hyprpm enable hyprglass
-- Si hyprpm no reconoce tu versión, usa la rama estable:
--   hyprpm add https://github.com/hyprnux/hyprglass origin/hyprland-0.56
--
-- Errores de esta config: hyprctl configerrors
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

-- El vidrio de la shell. Afinado para verse como la versión con foto de la
-- shell (shaders/liquidglass.frag), pero en vivo:
--   - Canto de lente (edge_height): la orilla es una pared de vidrio convexa
--     de 30 px de alto y 28 de ancho que dobla lo de atrás, como el labio de
--     la píldora de iOS. Más limpio en la esquina que el canto suave.
--   - Poco desenfoque, para que lo de atrás se lea.
--   - Colores vivos: el tema oscuro de hyprglass los apaga (brillo 0.82,
--     saturación 0.8, adaptive_dim 0.4); aquí van como la versión con foto.
--   - Sin brillos ni tinte (fresnel, specular, bevel, tint en 0): nada de
--     filos blancos; el oscuro lo pone la shell con su degradado de negro.
hg.preset("z0", {
    inherits = "clear",
    blur_strength = 0.5,
    refraction_strength = 1.2,
    chromatic_aberration = 0.5,
    edge_height = 30,
    edge_thickness_px = 28,
    fresnel_strength = 0.0,
    specular_strength = 0.0,
    bevel_strength = 0.0,
    tint_color = 0x00000000,
    dark = {
        brightness = 1.0,
        contrast = 1.0,
        saturation = 1.35,
        vibrancy = 0.2,
        adaptive_dim = 0.0,
    },
})

-- El marco. Es una sola capa: la franja, las pestañas y los cajones. Todo
-- es negro opaco salvo el cajón derecho, que se aclara hacia abajo; el
-- vidrio queda debajo y solo se ve ahí. `contour` le da su canto a la
-- orilla del cajón; el umbral deja fuera el hueco transparente del marco.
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
