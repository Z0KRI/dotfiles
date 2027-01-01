-- ~/.config/hypr/hyprland.lua
--
-- Punto de entrada de Hyprland (config Lua, 0.56+). Este archivo solo carga
-- módulos; cada cosa vive en su archivo:
--
--   theme/config/programs.lua                 apps y comandos compartidos
--   theme/config/look_feel.lua                bordes, sombras, animaciones
--   theme/config/glass.lua                    liquid glass en vivo (plugin hyprglass)
--   theme/config/keybindings.lua              atajos
--   theme/config/workspace_windows_rules.lua  reglas de ventanas y workspaces
--   theme/config/workspaces.lua               workspaces primarios + fullscreen automático
--   hosts/init.lua                            lo propio de cada máquina (va al final)
--
-- Ref: https://wiki.hypr.land/Configuring/Start/


------------------
---- MONITORS ----
------------------

-- Los monitores son de cada máquina: viven en hosts/<hostname>.lua.
-- Ref: https://wiki.hypr.land/Configuring/Basics/Monitors/


---------------------
---- MY PROGRAMS ----
---------------------

-- terminal / fileManager / menu viven en theme/config/programs.lua, para que
-- cualquier módulo los comparta. Cada módulo los pide por su cuenta con:
--     local p = require("theme.config.programs")


-------------------
---- AUTOSTART ----
-------------------

-- Ref: https://wiki.hypr.land/Configuring/Basics/Autostart/
--
-- OJO: "hyprland.start" se dispara UNA vez, al arrancar el compositor.
-- `hyprctl reload` no lo vuelve a lanzar: lo que agregues aquí arráncalo a
-- mano la primera vez. Y `exec_cmd` no avisa si el comando falla: pruébalo
-- antes en una terminal.
--
-- BlueFerry no va aquí: su servicio de usuario cuelga de default.target y
-- arranca solo al iniciar sesión.
hl.on("hyprland.start", function ()
    -- Historial del portapapeles (texto e imágenes). watch.sh arranca
    -- `wl-paste --watch sh store.sh`: guarda con cliphist y además apunta la
    -- hora y la app de cada copia, para que el panel diga "Copiado 10:07" y
    -- ponga la insignia de la app. install.sh y update.sh lo corren también,
    -- así un vigilante nuevo entra sin cerrar sesión.
    hl.exec_cmd('sh "$HOME/.config/quickshell/data/clipboard/watch.sh"')

    -- El agente de polkit (la ventana que pide tu contraseña) ya no es
    -- mate-polkit: es tu shell (quickshell/modules/polkit). Si qs no está
    -- corriendo y algo necesita permisos, arráncalo a mano:
    --   /usr/lib/mate-polkit/polkit-mate-authentication-agent-1 &

    -- Brillo y luz nocturna de la shell (gamma). Va ANTES que qs: la shell
    -- le manda lo guardado al arrancar y reintenta a los 3 s.
    -- --identity: sin él arranca con 6000 K de golpe hasta que qs lo corrige.
    hl.exec_cmd("hyprsunset --identity")

    -- Plugins de hyprpm (hyprglass). Se cargan después de leer la config,
    -- así que luego se recarga para que glass.lua ya los vea. Sin plugins,
    -- hyprpm falla y no recarga nada.
    hl.exec_cmd("hyprpm reload -n && hyprctl reload")

    -- Tu shell: barra, isla, Spotlight, Ajustes y notificaciones.
    --
    -- MALLOC_CONF=thp:never: que su memoria no use páginas enormes. Sin esto
    -- crecía sola con las horas (de 200 MB a más de 400) sin pedir nada: su
    -- reservador (jemalloc) devuelve al sistema lo que suelta, y el kernel,
    -- al juntar la memoria en bloques de 2 MB, se lo volvía a rellenar. Quien
    -- reinicie la shell debe lanzarla igual (update.sh, SessionRepository).
    hl.exec_cmd("env MALLOC_CONF=thp:never qs")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- Ref: https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Warp en Wayland nativo, no por XWayland. Por XWayland no le dice a nadie
-- dónde está su cursor de texto, y el indicador de Bloq Mayús no puede
-- ponerse debajo (quickshell/data/input/caps-caret.c). El precio, según
-- Warp: sin atajo global (global hotkey) para mostrarlo desde otra app.
hl.env("WARP_ENABLE_WAYLAND", "1")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- general / decoration / animaciones / layouts / misc viven en su módulo.
require("theme.config.look_feel")

-- Liquid glass en vivo para la shell. Sin el plugin no hace nada.
require("theme.config.glass")

-- El fix del cursor se queda aquí a propósito: no es estética del tema, es un
-- workaround de la máquina de casa (nouveau no pinta el cursor por hardware en
-- la RTX 5060 Ti). Revisar al migrar a nvidia-open-dkms.
hl.config({
    cursor = {
        no_hardware_cursors = true,
    },
})


---------------
---- INPUT ----
---------------

-- El teclado (kb_layout = "latam") y la config por dispositivo van en hosts/:
-- cada máquina declara lo suyo. Lo demás queda con los valores de Hyprland.
--
-- OJO: input.follow_mouse tiene que seguir distinto de 0 (el de fábrica es 1):
-- la isla aparece en el monitor enfocado, y eso es lo que la hace seguir al ratón.

-- Trackpad: desplazamiento natural, como en macOS. El contenido sigue a los
-- dedos: subes los dedos y la página sube. Solo toca a los trackpads; el
-- ratón con rueda se queda como está.
hl.config({
    input = {
        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Gestos de 3 dedos, como en macOS:
--   de lado  cambiar de escritorio
--   arriba   abrir Mission Control
--   abajo    cerrarlo
local p = require("theme.config.programs")

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

hl.gesture({
    fingers = 3,
    direction = "up",
    action = function() hl.dispatch(hl.dsp.global("quickshell:mission-open")) end
})

hl.gesture({
    fingers = 3,
    direction = "down",
    action = function() hl.dispatch(hl.dsp.global("quickshell:mission-close")) end
})


---------------------
---- KEYBINDINGS ----
---------------------

-- Ref: https://wiki.hypr.land/Configuring/Basics/Binds/
require("theme.config.keybindings")


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

require("theme.config.workspace_windows_rules")


-----------------------------------
---- CONFIG POR MÁQUINA (HOSTS) ----
-----------------------------------

-- Al final a propósito: lo que definan los hosts sobrescribe lo de arriba.
require("hosts.init")
