#!/bin/sh
# Compila caps-caret.c (si hace falta) y lo arranca. Lo usa
# data/input/CapsLockRepository.qml; qué hace el programa y qué mensajes manda
# lo explica la cabecera de caps-caret.c.
#
# Es C y no Python porque tiene que hablar el protocolo de métodos de entrada
# de Wayland (input-method-v2), y para eso no hay biblioteca empaquetada en
# Arch. Se compila aquí, la primera vez y cada vez que cambie el código, en la
# caché: así un `git pull` con cambios se nota al reiniciar la shell, sin un
# paso aparte. Necesita base-devel, wayland, cairo y pango (install.sh), y para
# la autocorrección (autocorrect.c), hunspell.
#
# Si no compila, manda {"error": …} como lo haría el programa y sale con 1.

set -u

here=$(dirname "$(readlink -f "$0")")
out="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/caps-caret"
bin="$out/caps-caret"
protocol="$here/protocols/input-method-unstable-v2.xml"
words="$here/words/es-en.txt"

# La autocorrección necesita hunspell. Si no está, se compila sin ella y Bloq
# Mayús funciona igual; en cuanto lo instales, se vuelve a compilar con ella.
spell=""
hunspell_flags=""
if hunspell_flags=$(pkg-config --cflags --libs hunspell 2>/dev/null); then
    spell="yes"
fi

stale() {
    [ ! -x "$bin" ] || [ "$here/caps-caret.c" -nt "$bin" ] \
        || [ "$here/autocorrect.c" -nt "$bin" ] || [ "$here/autocorrect.h" -nt "$bin" ] \
        || [ "$protocol" -nt "$bin" ] || [ "$0" -nt "$bin" ] \
        || [ "$(cat "$out/spell" 2>/dev/null)" != "$spell" ]
}

fail() {
    printf '{"error": "no se pudo compilar caps-caret: %s"}\n' "$1"
    exit 1
}

if stale; then
    mkdir -p "$out" || fail "no pude crear $out"
    for tool in cc wayland-scanner pkg-config; do
        command -v "$tool" >/dev/null 2>&1 || fail "falta $tool (base-devel, wayland)"
    done
    flags=$(pkg-config --cflags --libs wayland-client cairo pangocairo 2>/dev/null) \
        || fail "faltan wayland, cairo o pango"

    wayland-scanner client-header "$protocol" "$out/input-method-unstable-v2-client-protocol.h" \
        && wayland-scanner private-code "$protocol" "$out/input-method-unstable-v2-protocol.c" \
        || fail "wayland-scanner no entendió el protocolo"

    set -- "$here/caps-caret.c" "$out/input-method-unstable-v2-protocol.c"
    if [ -n "$spell" ]; then
        set -- "$@" "$here/autocorrect.c" -DWITH_AUTOCORRECT
        flags="$flags $hunspell_flags"
    fi

    # Se compila a un nombre aparte y se cambia al final: si falla, el que ya
    # funcionaba se queda.
    # shellcheck disable=SC2086
    cc -O2 -Wall -o "$bin.new" -I"$out" -I"$here" "$@" $flags -lm >&2 \
        && mv -f "$bin.new" "$bin" && printf '%s' "$spell" > "$out/spell" \
        || fail "el compilador dio error (míralo en el log de qs)"
fi

exec "$bin" "$words"
