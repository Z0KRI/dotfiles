-- ~/.config/hypr/theme/config/workspace_windows_rules.lua
--
-- Ref: https://wiki.hypr.land/Configuring/Basics/Window-Rules/
--      https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
--
-- El orden importa: las reglas se evalúan de arriba hacia abajo.

-- La política de fullscreen automático y los workspaces primarios viven en su
-- propio módulo, porque los hosts también necesitan declararlos.
require("theme.config.workspaces")

-- Las ventanas que siempre deben flotar (PiP, inicio de sesión de Google)
-- viven en su propio módulo: algunas necesitan reaccionar a un título que
-- llega tarde, y eso una window rule no lo puede hacer.
require("theme.config.float_rules")


-------------------------
---- WORKSPACE RULES ----
-------------------------

-- "Smart gaps": si en un workspace solo hay UNA ventana en mosaico, se le
-- quitan gaps, borde y esquinas.
--
-- OJO: r[2-99] asume que el primario es el 1, igual que hacía la tabla vieja.
-- Los selectores de workspace son C++, no pueden consultar la tabla de
-- primarios, así que esto no se puede hacer dinámico. En la máquina del
-- trabajo, el workspace 2 es primario y aun así entra aquí.
-- Es puramente cosmético: afecta a gaps y borde, no al mosaico.
hl.workspace_rule({ workspace = "r[2-99]w[tv1]", gaps_in = 0, gaps_out = 0 })

hl.window_rule({
    name  = "solo-sin-adornos",
    match = { float = false, workspace = "r[2-99]w[tv1]" },

    border_size = 0,
    rounding    = 0,
})


----------------------
---- WINDOW RULES ----
----------------------

-- Ignora las peticiones de maximizar de todas las apps.
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- El Picture-in-Picture se movió a theme/config/float_rules.lua, junto con
-- las demás ventanas que deben flotar. Allí se declara una sola vez y sirve
-- tanto para la window rule como para el respaldo por evento.

-- Gestor de archivos siempre flotante, centrado y al 60 % × 65 % del monitor.
--
-- Desde Hyprland 0.57, `size` son dos EXPRESIONES matemáticas (las calcula
-- muParser, ver helpers/math/Expression.cpp), con variables como monitor_w y
-- monitor_h. Los porcentajes ("60% 65%") ya no se entienden: la regla falla
-- en silencio (solo queda "failed to parse" en el log) y Nautilus abre del
-- tamaño que él guardó, que era la pantalla entera.
--
-- Sin persistent_size: con él, Hyprland guarda el tamaño con el que cierras
-- la ventana y lo pone por encima de `size`. Lo guarda en memoria, así que
-- un tamaño malo (cerrarla en pantalla completa, o los 1920×1080 de cuando
-- esta regla fallaba) se queda hasta reiniciar Hyprland.
hl.window_rule({
    name  = "nautilus-float",
    match = { class = [[^org\.gnome\.Nautilus$]] },

    float  = true,
    size   = { "monitor_w * 0.6", "monitor_h * 0.65" },
    center = true,
})

-- Ajustes de tu shell (Quickshell): flotante y centrado, como los Ajustes
-- del Sistema de macOS. Quickshell abre sus ventanas con la clase
-- org.quickshell; el título es lo que distingue a esta.
-- Confírmalo con la ventana abierta: hyprctl clients | grep -A4 Ajustes
-- (el título lo pone quickshell/modules/settings/SettingsWindow.qml).
hl.window_rule({
    name  = "quickshell-settings",
    match = {
        class = [[^org\.quickshell$]],
        title = [[^Ajustes del Sistema$]],
    },

    float  = true,
    size   = "860 620",
    center = true,
})

-- La ventana que pide tu contraseña (agente de polkit): flotante y al
-- centro. Sin esto abre en mosaico, y las ventanas flotantes (Ajustes) se
-- dibujan ENCIMA de las de mosaico: la contraseña quedaba escondida detrás
-- de Ajustes y parecía que "no hacía nada" (Idioma y región, Teclado,
-- Batería, Fecha y hora, limpiar la caché de pacman…).
-- Confírmalo con la ventana abierta: hyprctl clients | grep -i -A4 polkit
hl.window_rule({
    name  = "polkit-agent",
    match = {
        class = [[^(polkit-mate-authentication-agent-1|polkit-gnome-authentication-agent-1|org\.kde\.polkit-kde-authentication-agent-1|hyprpolkitagent)$]],
    },

    float  = true,
    center = true,
})

-- Arregla problemas de arrastre con XWayland
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Hyprland-run
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})


---------------------
---- LAYER RULES ----
---------------------

-- Las "capas" son las ventanas de la shell (layer-shell): la barra, la isla,
-- Spotlight. Se reconocen por su namespace, el WlrLayershell.namespace de cada
-- ventana de qs. Ref: https://wiki.hypr.land/Configuring/Basics/Window-Rules/

-- El marco es negro y opaco salvo el cajón derecho (Centro de control), que
-- se vuelve transparente hacia abajo, sin desenfoque: así se ve lo de atrás.
-- Si un día lo quieres esmerilado, esto desenfoca lo semitransparente
-- (ignore_alpha deja fuera el hueco del marco, que es transparente del todo):
--
-- hl.layer_rule({
--     name = "z0-frame-glass",
--     match = { namespace = "z0-frame" },
--     blur = true,
--     ignore_alpha = 0.01,
-- })

-- slurp (elegir la zona de una captura) se va de golpe. Con el desvanecido de
-- las demás capas, su marco negro seguía en pantalla unos 150 ms y salía en la
-- foto (quickshell/data/system/CaptureRepository.qml).
hl.layer_rule({
    name  = "slurp-sin-desvanecer",
    match = { namespace = "selection" },

    no_anim = true,
})

-- La pastilla de Bloq Mayús y las esquinas de redimensionar (modules/caps y
-- modules/resize) son capas que la shell crea solo cuando hacen falta.
--   - Sin desvanecido: la pastilla trae su propio rebote, y las esquinas no
--     deben aparecer ni irse con un fundido.
--   - order: Hyprland apila las capas de un mismo nivel por orden de llegada,
--     y estas llegan después que el marco, la isla y los cajones. Con un
--     order mayor que el 0 de las demás quedan debajo de ellas, como cuando
--     existían desde el arranque: una esquina nunca le quita el clic a la
--     barra ni a un cajón abierto.
hl.layer_rule({
    name  = "caps-sin-desvanecer",
    match = { namespace = "quickshell-caps" },

    no_anim = true,
    order = 1,
})

hl.layer_rule({
    name  = "resize-sin-desvanecer",
    match = { namespace = "quickshell-resize" },

    no_anim = true,
    order = 1,
})

-- Los namespaces, por si un día agregas una:
--   z0-frame      el marco (barra, menús, Centro de control, notificaciones)
--   z0-reserve    lo que aparta las ventanas del marco (invisible)
--   z0-island     la isla
--   z0-launcher   Spotlight
--   z0-clipboard  el portapapeles
--   z0-polkit     la ventana de la contraseña
--   z0-capture    el velo que esconde el cursor al tomar una captura
