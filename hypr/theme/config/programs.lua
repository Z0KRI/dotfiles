-- ~/.config/hypr/theme/config/programs.lua
--
-- Apps y comandos que comparten los módulos. Cada uno lo pide con:
--     local p = require("theme.config.programs")

local M = {}

M.mainMod = "SUPER" -- tecla "Windows" (o Cmd en un teclado Mac) como modificador principal

M.terminal     = "warp-terminal"
M.fileManager  = "nautilus"

-- La puerta de la shell para scripts y la terminal: su IPC
-- (qs ipc call <objetivo> <función>). Los atajos de teclado ya casi no la
-- usan: van directo con hl.dsp.global (keybindings.lua explica por qué). Lo
-- usan todavía el brillo, los medios, las capturas y el bloqueo.
M.menu     = "qs ipc call launcher open"
-- El panel del portapapeles, en la esquina de abajo a la derecha (como Win + V).
-- Llamarlo otra vez con el panel abierto lo cierra.
M.clipboard = "qs ipc call clipboard toggle"
-- Mission Control: un escritorio por tarjeta, desde el borde de abajo.
M.mission  = "qs ipc call mission toggle"
-- Los gestos del trackpad abren y cierran por separado (no toggle): deslizar
-- hacia arriba con Mission Control ya abierto no debe cerrarlo.
M.missionOpen  = "qs ipc call mission open"
M.missionClose = "qs ipc call mission close"
M.settings = "qs ipc call settings toggle"
-- La chuleta: todos estos atajos, en una lista que se busca. La lee del
-- propio keybindings.lua, así que lo que agregues ahí sale aquí solo.
M.shortcuts = "qs ipc call shortcuts toggle"

-- Capturas: se guardan en Imágenes/Capturas y quedan en el portapapeles,
-- igual que el botón del Centro de control. Funciones: region, screen.
M.capture  = "qs ipc call capture"

-- La fila de arriba del teclado Mac (keybindings.lua › TECLAS ESPECIALES).
-- Launchpad (F4) es Spotlight en Aplicaciones; si ya está abierto ahí, lo cierra.
M.launchpad  = "qs ipc call launcher mode apps"
-- Funciones: up, down. Sube o baja un paso de 16 y la isla enseña el nivel.
M.brightness = "qs ipc call brightness"
-- Funciones: playPause, next, previous. Lo que suena, el mismo de la isla.
M.media      = "qs ipc call media"
-- Bloquear la pantalla (la de la shell, no hyprlock).
M.lock       = "qs ipc call lock lock"

return M
