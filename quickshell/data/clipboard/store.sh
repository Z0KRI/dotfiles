#!/bin/sh
# El vigilante del portapapeles. Lo arranca Hyprland (hyprland.lua):
#
#     wl-paste --watch sh ~/.config/quickshell/data/clipboard/store.sh
#
# wl-paste corre este script CADA vez que copias algo, con lo copiado en la
# entrada estándar y dos variables:
#
#     CLIPBOARD_STATE   "data" (hay algo), "nil" (se vació) o "sensitive"
#                       (lo copió un gestor de contraseñas)
#     CLIPBOARD_TYPE    el tipo MIME que eligió (text/plain, image/png…)
#
# Antes la línea era `wl-paste --watch cliphist store`. Este script hace lo
# mismo y además apunta lo que cliphist no guarda: CUÁNDO lo copiaste y DESDE
# QUÉ APP. Con eso el panel puede decir "Texto · Copiado 10:07" y ponerle a
# cada fila la insignia de la app, como macOS.
#
# Lo apunta en una línea por copia, separada por tabuladores:
#
#     ${XDG_STATE_HOME:-~/.local/state}/z0-clipboard/meta.tsv
#     id      hora unix   clase de la ventana   tipo MIME
#     812     1766246820  zen                   text/plain;charset=utf-8
#
# El id es el que le dio cliphist; el panel cruza las dos listas por él.

dir="${XDG_STATE_HOME:-$HOME/.local/state}/z0-clipboard"
meta="$dir/meta.tsv"
carry="$dir/carry"

mkdir -p "$dir"

# "Historial del portapapeles" apagado en Ajustes: se copia normal, pero no
# se guarda nada. Igual hay que leer la entrada: si no, la app que copió se
# queda escribiendo a una tubería que nadie lee.
if [ -e "$dir/paused" ]; then
    cat >/dev/null
    exit 0
fi

# Contraseñas y "se vació": eso lo resuelve cliphist solo (las contraseñas
# no las guarda y un portapapeles vacío no agrega nada). No hay nada que
# apuntar, así que se le pasa todo tal cual, como antes.
if [ "$CLIPBOARD_STATE" != "data" ]; then
    exec cliphist store
fi

# Si la copia la hizo el PROPIO panel (elegiste algo del historial), la
# ventana activa es a donde vas a pegar, no de donde salió. El panel deja la
# app original en `carry` justo antes de copiar; si es de hace un momento,
# manda ella. Se lee y se borra YA, pase lo que pase después: si se quedara,
# la siguiente copia de verdad se llevaría esa app.
carried=0
if [ -f "$carry" ]; then
    age=$(( $(date +%s) - $(stat -c %Y "$carry" 2>/dev/null || echo 0) ))
    if [ "$age" -le 5 ]; then
        carried=1
        from=$(cat "$carry")
    fi
    rm -f "$carry"
fi

# El id de la entrada más nueva ANTES y DESPUÉS de guardar. Si no cambió,
# cliphist no guardó nada (era solo espacios, por ejemplo) y no se apunta.
# Si copias algo que ya estaba, cliphist borra la vieja y la guarda arriba con
# un id NUEVO: por eso esto también funciona para "volver a copiar".
top() {
    cliphist list 2>/dev/null | head -n 1 | cut -f 1
}

before=$(top)
cliphist store || exit $?
after=$(top)

[ -n "$after" ] && [ "$after" != "$before" ] || exit 0

# De qué app vino: la ventana activa en este momento. Hyprland responde en
# JSON; la línea que importa es  "class": "zen",  y se saca con sed (jq no
# viene en todas las instalaciones).
if [ "$carried" = 1 ]; then
    app=$from
else
    app=$(hyprctl activewindow -j 2>/dev/null \
        | sed -n 's/^[[:space:]]*"class": "\(.*\)",$/\1/p' | head -n 1)
fi

printf '%s\t%s\t%s\t%s\n' "$after" "$(date +%s)" "$app" "$CLIPBOARD_TYPE" >> "$meta"

# Que no crezca para siempre: cliphist guarda 750 entradas como mucho, así
# que más de 2000 líneas ya son casi todas de entradas que no existen.
if [ "$(wc -l < "$meta")" -gt 2000 ]; then
    tail -n 1000 "$meta" > "$meta.tmp" && mv "$meta.tmp" "$meta"
fi
