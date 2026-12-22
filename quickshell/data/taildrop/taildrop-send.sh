#!/usr/bin/env bash
# Manda archivos Y CARPETAS con Taildrop.
#
#   taildrop-send.sh <ip-del-dispositivo> <ruta>…
#
# Taildrop solo sabe mandar archivos sueltos ("directories not supported").
# Este script es el que lo arregla: cada carpeta se comprime en un .zip con un
# nombre que la delata —"Fotos (carpeta).zip"— y se manda como un archivo más.
# Del otro lado, taildrop-receive.sh reconoce ese nombre y la descomprime sola
# en Downloads. Si el que recibe es el iPhone o Windows, le llega el .zip con
# un nombre que se entiende y lo abre con un toque.
#
# Lo corre TaildropRepository.qml dentro de `script` (para que la CLI pinte su
# barra de progreso, ver ahí). Mientras comprime avisa con una línea
#   # comprimiendo Fotos
# que el repositorio lee para que la isla diga "Comprimiendo".
#
# Los .zip temporales van a ~/.cache/taildrop (en disco: una carpeta de
# varios GB no cabe en la RAM de /run) y se borran al terminar, salga bien,
# mal o lo canceles.

set -euo pipefail

target="$1"
shift

work=""
cleanup() {
    if [[ -n "$work" ]]; then
        rm -rf -- "$work"
    fi
}
trap cleanup EXIT
# Cancelar (la shell mata el proceso) también pasa por cleanup.
trap 'exit 130' INT TERM HUP

send=()
for path in "$@"; do
    path="${path%/}"
    if [[ -d "$path" ]]; then
        if [[ -z "$work" ]]; then
            mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/taildrop"
            work="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/taildrop/envio-XXXXXX")"
        fi

        name="$(basename -- "$path")"
        echo "# comprimiendo $name"

        # Una subcarpeta por carpeta: dos carpetas que se llamen igual
        # ("Fotos" de dos lugares) no se pisan el .zip.
        slot="$(mktemp -d "$work/XXXXXX")"
        zip="$slot/$name (carpeta).zip"

        # -a: el formato sale de la extensión (.zip). -C entra a la carpeta
        # de arriba para que el .zip guarde "Fotos/…" y no la ruta completa.
        bsdtar -a -cf "$zip" -C "$(dirname -- "$path")" -- "$name"
        send+=("$zip")
    else
        send+=("$path")
    fi
done

# Sin `exec`: al terminar hay que volver aquí para borrar los .zip.
tailscale file cp -- "${send[@]}" "$target:"
