#!/bin/sh
# Deja corriendo el vigilante del portapapeles, y solo uno:
#
#     wl-paste --watch sh <esta carpeta>/store.sh
#
# Lo usan tres:
#   - Hyprland al arrancar (hyprland.lua, "hyprland.start").
#   - ./install.sh y ./update.sh, para no tener que cerrar sesión cuando el
#     vigilante cambia: si encuentran el viejo (`wl-paste --watch cliphist
#     store`) lo cambian por este.
#
# Se puede correr las veces que sea: si el bueno ya está corriendo, no hace
# nada. Editar store.sh no necesita esto: wl-paste lo vuelve a leer en cada
# copia.

store="$(cd "$(dirname "$0")" && pwd)/store.sh"

# Fuera de una sesión gráfica (por SSH, en una TTY) no hay portapapeles que
# vigilar.
if [ -z "$WAYLAND_DISPLAY" ]; then
    echo "sin sesión de Wayland: el vigilante lo arranca Hyprland al entrar"
    exit 0
fi

for program in wl-paste cliphist; do
    if ! command -v "$program" >/dev/null 2>&1; then
        echo "falta $program (./install.sh): el historial no se guarda"
        exit 1
    fi
done

# ¿Ya está el bueno? pgrep -f busca en la línea de comandos completa.
if pgrep -f "wl-paste --watch sh $store" >/dev/null 2>&1; then
    echo "vigilante del portapapeles: ya corría"
    exit 0
fi

# El viejo, o uno de otra ruta (dotfiles movidos de carpeta). Dos a la vez
# guardarían todo dos veces.
pkill -f "wl-paste --watch cliphist store" 2>/dev/null
pkill -f "wl-paste --watch sh .*/data/clipboard/store.sh" 2>/dev/null

# setsid: suelto de esta terminal, para que cerrarla no lo mate.
setsid -f wl-paste --watch sh "$store" >/dev/null 2>&1 </dev/null
echo "vigilante del portapapeles: arrancado"
