#!/bin/sh
# Compila boost-hold.c (si hace falta) y lo arranca. Lo usa
# data/power/BoostRepository.qml; qué hace el programa y qué mensajes manda
# lo explica la cabecera de boost-hold.c.
#
# Se compila aquí, la primera vez y cada vez que cambie el código, en la
# caché (como caps-caret): un `git pull` con cambios se nota al reiniciar la
# shell, sin un paso aparte. Es un solo archivo y tarda un segundo. Necesita
# cc (base-devel) y las cabeceras de libsystemd (systemd-libs, que ya trae
# cualquier Arch).
#
# Si no se puede compilar, lo dice como lo diría el programa
# ({"unavailable": "compiler"}) y sale con 0: no es un fallo que reintentar,
# es que en este equipo no hay impulso.

set -u

here=$(dirname "$(readlink -f "$0")")
out="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/boost-hold"
bin="$out/boost-hold"

stale() {
    [ ! -x "$bin" ] || [ "$here/boost-hold.c" -nt "$bin" ] || [ "$0" -nt "$bin" ]
}

unavailable() {
    printf '{"unavailable": "compiler", "detail": "%s"}\n' "$1"
    exit 0
}

if stale; then
    mkdir -p "$out" || unavailable "no pude crear $out"
    for tool in cc pkg-config; do
        command -v "$tool" >/dev/null 2>&1 || unavailable "falta $tool (base-devel)"
    done
    flags=$(pkg-config --cflags --libs libsystemd 2>/dev/null) \
        || unavailable "faltan las cabeceras de libsystemd (systemd-libs)"

    # Se compila a un nombre aparte y se cambia al final: si falla, el que ya
    # funcionaba se queda. Al binario se le pone la fecha de ANTES de compilar:
    # si el código cambia mientras tanto, la próxima vez se nota.
    # Lo que diga el compilador sale por stderr, y BoostRepository lo pasa al
    # log de la shell (qs log).
    # (Con touch y no con `: >`: si falla la redirección de un builtin
    # especial, sh termina ahí mismo y no llega al `||`.)
    touch "$out/stamp" 2>/dev/null || unavailable "no pude escribir en $out"
    # shellcheck disable=SC2086
    cc -O2 -Wall -o "$bin.new" "$here/boost-hold.c" $flags >&2 \
        && touch -r "$out/stamp" "$bin.new" \
        && mv -f "$bin.new" "$bin" \
        || unavailable "el compilador dio error (míralo con: qs log)"
fi

# El primer argumento es la ruta del socket por el que la shell manda las
# órdenes (lo decide BoostRepository).
exec "$bin" "$@"
