-- ~/.config/hypr/theme/config/keybindings.lua
--
-- Migrado desde themes/mac/config/keybindigs.conf (hyprlang -> lua)
-- Ref: https://wiki.hypr.land/Configuring/Basics/Binds/
--      https://wiki.hypr.land/Configuring/Basics/Dispatchers/
--
-- OJO: si dos binds usan la misma combinación, Hyprland ejecuta LOS DOS.
-- Antes de agregar uno, busca que la combinación esté libre.

local p  = require("theme.config.programs")
local ws = require("theme.config.workspaces")

local mainMod = p.mainMod


-------------------
---- SPOTLIGHT ----
-------------------

-- Los atajos de la shell van DIRECTO a ella: hl.dsp.global("quickshell:<nombre>")
-- lo recibe un GlobalShortcut con ese nombre en quickshell/modules, sin
-- arrancar `qs ipc call` (ese programa tarda 55-80 ms en una máquina
-- modesta, y era tiempo muerto antes de cada apertura). Los comandos de
-- programs.lua (el IPC) siguen sirviendo para scripts y la terminal.
--
-- El nombre vive en tres sitios: aquí, en el GlobalShortcut y en la chuleta
-- (quickshell/data/hyprland/binds.py, GLOBALES). `./install.sh --check`
-- revisa que coincidan: si no, la tecla no hace nada y nadie avisa.
--
-- Siguen por comando (exec_cmd) los que llevan `locked` o `repeating`
-- (brillo, medios), las capturas y el bloqueo.
hl.bind(mainMod .. " + SPACE", hl.dsp.global("quickshell:launcher"))

-- El portapapeles. No es SUPER + V (como Win + V) porque ese ya flota la
-- ventana (abajo, WINDOW ACTIONS). Dentro de Spotlight, SUPER + 1/2/3
-- cambian de modo: no les pongas binds aquí o Hyprland se los quedaría.
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.global("quickshell:clipboard"))


-----------------
---- AJUSTES ----
-----------------

-- Como Cmd + , en macOS. "comma" es el nombre de la tecla (keysym), y es
-- la misma en el teclado latam.
hl.bind(mainMod .. " + comma", hl.dsp.global("quickshell:settings"))


-----------------
---- CHULETA ----
-----------------

-- Todos tus atajos, en una lista que se busca. SUPER + K de "keys": SUPER + /
-- sería lo convencional, pero en el teclado latam la barra sale con Shift + 7
-- y el atajo acabaría siendo de tres teclas.
hl.bind(mainMod .. " + K", hl.dsp.global("quickshell:shortcuts"))


-----------------------------
---- SYSTEM FUNDAMENTALS ----
-----------------------------

-- Log out
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exit())

-- Bloquear la pantalla: CTRL + SUPER + Q como Ctrl + Cmd + Q en macOS, y
-- SUPER + L como Win + L. Sin `locked`: con la pantalla bloqueada no hace
-- falta.
hl.bind(mainMod .. " + CTRL + Q", hl.dsp.exec_cmd(p.lock))
hl.bind(mainMod .. " + L",        hl.dsp.exec_cmd(p.lock))

-- Laptop: bloquear al cerrar la tapa. Si logind suspende, la shell ya
-- bloquea antes de dormir (data/session/SleepRepository); esto cubre el caso
-- en que logind NO suspende (HandleLidSwitch=ignore, o conectada a la
-- corriente con HandleLidSwitchExternalPower=ignore): la pantalla solo se
-- apagaba y al abrir no pedía contraseña. `locked`: también con la pantalla
-- ya bloqueada (no hace nada, la shell no bloquea dos veces). El nombre
-- "Lid Switch" es el de casi todas las laptops: `hyprctl devices` lo dice.
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd(p.lock), { locked = true })

-- Cierra la ventana activa y, si el workspace queda vacío, vuelve al 1.
-- (antes: scripts/close_window.sh)
local function closeWindow()
    hl.dispatch(hl.dsp.window.close())

    -- El cierre no es instantáneo: damos un respiro antes de contar ventanas.
    -- hl.timer en lugar de sleep, porque las callbacks corren en el event
    -- loop del compositor y un sleep congelaría el escritorio.
    hl.timer(function()
        local active = hl.get_active_workspace()
        if active and active.is_empty then
            hl.dispatch(hl.dsp.focus({ workspace = 1 }))
        end
    end, { timeout = 100, type = "oneshot" })
end

hl.bind(mainMod .. " + Q", closeWindow)

-- Manda la ventana al primer workspace libre por encima del actual y la pone
-- en fullscreen (estilo Spaces de macOS). Repetir el bind sobre esa misma
-- ventana deshace el modo y la devuelve a su workspace de origen.
-- (antes: scripts/maximize_window.sh)

-- [stable_id de la ventana] = id del workspace del que salió
local maximizedFrom = {}

-- Si la ventana se cierra estando maximizada, soltamos su registro
hl.on("window.close", function(w)
    if w then maximizedFrom[w.stable_id] = nil end
end)

local function maximizeOnFreeWorkspace()
    local win = hl.get_active_window()
    if not win then return end

    local origin = maximizedFrom[win.stable_id]

    -- Ya la habíamos maximizado: deshacer y devolverla a donde estaba.
    -- El workspace temporal queda vacío y Hyprland lo elimina solo.
    if origin then
        maximizedFrom[win.stable_id] = nil
        hl.dispatch(hl.dsp.window.fullscreen({ action = "unset" }))
        hl.timer(function()
            hl.dispatch(hl.dsp.window.move({ workspace = origin }))
        end, { timeout = 100, type = "oneshot" })
        return
    end

    local current = win.workspace
    if not current then return end

    local taken = {}
    for _, w in pairs(hl.get_workspaces()) do
        taken[w.id] = true
    end

    local target = current.id + 1
    while taken[target] do
        target = target + 1
    end

    maximizedFrom[win.stable_id] = current.id

    -- Apagar sync_fullscreen ANTES: así la app nunca se entera de que está en
    -- fullscreen y no lo guarda para la próxima vez que la abras.
    hl.dispatch(hl.dsp.window.set_prop({ prop = "sync_fullscreen", value = "false" }))

    hl.dispatch(hl.dsp.window.move({ workspace = target }))

    hl.timer(function()
        hl.dispatch(hl.dsp.window.fullscreen())
    end, { timeout = 100, type = "oneshot" })
end

hl.bind("CONTROL + " .. mainMod .. " + F", maximizeOnFreeWorkspace)

hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(p.fileManager))
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(p.terminal))


---------------------------------
---- MOVING BETWEEN WORKSPACES --
---------------------------------

-- Como Ctrl + flechas en macOS.
hl.bind("CONTROL + left",  hl.dsp.focus({ workspace = "m-1" }))
hl.bind("CONTROL + right", hl.dsp.focus({ workspace = "m+1" }))

-- Mission Control, como Ctrl + ↑ en macOS (y F3 en el teclado Apple, abajo).
hl.bind("CONTROL + up", hl.dsp.global("quickshell:mission"))


---------------------
---- SCREENSHOTS ----
---------------------

-- Las hace tu shell (qs), igual que el botón del Centro de control:
-- Imágenes/Capturas/Captura_<fecha>.png y al portapapeles.
hl.bind(mainMod .. " + SHIFT + 3", hl.dsp.exec_cmd(p.capture .. " screen"))  -- como Cmd+Shift+3
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(p.capture .. " region"))  -- como Win+Shift+S


--------------------------------------------
---- MOVE ACTIVE WINDOW TO A WORKSPACE -----
--------------------------------------------

-- SUPER + ALT + [0-9]  (el 0 mapea al workspace 10)
-- Con ALT y no con SHIFT: SUPER + SHIFT + 3 es la captura de pantalla.
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + ALT + " .. key, hl.dsp.window.move({ workspace = i }))
end


-------------------------
---- WINDOW ACTIONS -----
-------------------------

-- Flotar/desflotar cambia cuántas ventanas hay en mosaico, y Hyprland no
-- emite ningún evento por eso: la política de fullscreen automático
-- (workspaces.lua) se repasa desde aquí.
hl.bind(mainMod .. " + V", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    ws.repasar()
end)

-- Escape manual para las emergentes de inicio de sesión que float_rules.lua
-- no reconozca por el título: flota y centra la ventana activa de un golpe.
hl.bind("CONTROL + " .. mainMod .. " + V", function()
    require("theme.config.float_rules").flotarYCentrarActiva()
    ws.repasar()
end)

hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())          -- dwindle
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle


-------------------------------------------
---- MOVE FOCUS WITH mainMod + ARROWS -----
-------------------------------------------

hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))


----------------------------------------
---- SPECIAL WORKSPACE (SCRATCHPAD) ----
----------------------------------------

hl.bind(mainMod .. " + S",       hl.dsp.workspace.toggle_special("magic"))
-- Con ALT, igual que mover a un workspace: SUPER + SHIFT + S es la captura.
hl.bind(mainMod .. " + ALT + S", hl.dsp.window.move({ workspace = "special:magic" }))


-------------------------------
---- MOVE WINDOW POSITION -----
-------------------------------

hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.swap({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.swap({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.swap({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.swap({ direction = "down" }))


-------------------------------
---- RESIZE ACTIVE WINDOW -----
-------------------------------

-- relative = true  ->  x/y son un delta en píxeles (el "resizeactive 100 0" viejo)
hl.bind(mainMod .. " + minus",         hl.dsp.window.resize({ x = -100, y = 0,    relative = true }))
hl.bind(mainMod .. " + plus",          hl.dsp.window.resize({ x = 100,  y = 0,    relative = true }))
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.window.resize({ x = 0,    y = -100, relative = true }))
hl.bind(mainMod .. " + SHIFT + plus",  hl.dsp.window.resize({ x = 0,    y = 100,  relative = true }))


-----------------------------------------
---- SCROLL THROUGH WORKSPACES ----------
-----------------------------------------

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))


------------------------------------------------
---- MOVE/RESIZE WINDOWS WITH mainMod + LMB/RMB
------------------------------------------------

-- equivalente a bindm
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })


-----------------------------
---- MULTIMEDIA KEYS --------
-----------------------------

-- equivalente a bindel: locked = funciona con la pantalla bloqueada,
--                       repeating = se repite si mantienes la tecla
-- "-l 1" = tope en 100 %, la misma regla que tu shell (domain/audio/Audio.qml).
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })


-------------------------------------------
---- TECLAS ESPECIALES (TECLADO APPLE) ----
-------------------------------------------

-- La fila de arriba del teclado Apple, como en macOS. Quien la convierte es
-- el driver de Apple del kernel (hid_apple), y solo en los teclados Apple:
-- F1 manda XF86MonBrightnessDown, F8 XF86AudioPlay, etc. En el Dell, el ROG
-- o cualquier otro, F1–F12 siguen mandando F1–F12 y estos atajos no los
-- tocan. Si alguno trae teclas de música, volumen o búsqueda propias (en
-- muchos, con Fn), mandan estos mismos códigos y también sirven.
-- Con "Usar F1, F2… como estándar" (Ajustes › Teclado) en el Apple salen con fn.
--
--   F1 / F2     brillo (la isla enseña el nivel)
--   F3          Mission Control (XF86LaunchA): el de tu shell
--   F4          Launchpad (XF86LaunchB) o la lupa de los de 2021 (XF86Search)
--   F7 F8 F9    anterior / reproducir-pausar / siguiente
--   F10–F12     volumen: los de arriba (MULTIMEDIA KEYS)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(p.brightness .. " up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(p.brightness .. " down"), { locked = true, repeating = true })

hl.bind("XF86LaunchA", hl.dsp.global("quickshell:mission"))
hl.bind("XF86LaunchB", hl.dsp.global("quickshell:launcher-apps"))
hl.bind("XF86Search",  hl.dsp.global("quickshell:launcher"))

-- locked: siguen sirviendo con la pantalla bloqueada, como en el iPhone.
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd(p.media .. " playPause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(p.media .. " playPause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd(p.media .. " next"),      { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd(p.media .. " previous"),  { locked = true })


-----------------
---- IMPULSO ----
-----------------

-- ⌘ (SUPER) sola, AL PRESIONARSE, le avisa a la shell de que viene un
-- atajo: así el procesador ya está despierto cuando llega la segunda tecla
-- (el impulso al interactuar: quickshell/domain/power/Boost.qml). Medido en
-- una MacBook de 12" (con el turbo encendido): Spotlight pinta su primer
-- cuadro en 60 ms en vez de 170.
--
--   non_consuming   la tecla sigue su camino: ⌘ + lo que sea funciona igual.
--   ignore_mods     también si ya tenías Shift o Ctrl apretados.
--
-- Un límite conocido: se ata por el NOMBRE de la tecla (SUPER_L), no por lo
-- que hace. En un teclado con ⌘ y ⌥ intercambiadas (Ajustes › Teclado), el
-- aviso puede salir con la tecla física equivocada: se pierde la ventaja
-- en ese teclado, y nada más. Sin probar; el teclado interno no cambia.
--
-- No sale en la chuleta (no es un atajo tuyo). Va al final y dentro de
-- pcall a propósito: si una versión de Hyprland no entendiera estas
-- banderas, se pierde el aviso y nada más, no el resto de tu config.
pcall(function()
    hl.bind("SUPER_L", hl.dsp.global("quickshell:warmup"), { non_consuming = true, ignore_mods = true })
    hl.bind("SUPER_R", hl.dsp.global("quickshell:warmup"), { non_consuming = true, ignore_mods = true })
end)
