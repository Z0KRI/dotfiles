#!/usr/bin/env bash
# El receptor de Taildrop: lo corre taildrop.service (systemd/ en tus
# dotfiles), no la shell.
#
# Hace dos cosas:
#
#   1. Lo de siempre: `tailscale file get --loop` espera y mueve a Downloads
#      lo que te mandas. Con --verbose escribe una línea por archivo:
#          wrote foto.jpg as /home/zokri/Downloads/foto.jpg (48213 bytes)
#
#   2. Lo nuevo: si lo que llegó es una carpeta —un .zip con el nombre que
#      le pone taildrop-send.sh, "Fotos (carpeta).zip"— la descomprime en
#      Downloads/Fotos y borra el .zip. En lugar de la línea "wrote" escribe:
#          unzipped Fotos as /home/zokri/Downloads/Fotos (1048576 bytes)
#      (los bytes son los del .zip que llegó).
#
# Todo lo que se escribe aquí va al registro de systemd, y la shell lo lee
# (data/taildrop/TaildropRepository.qml) para avisarte en la isla. Si la
# shell está cerrada, la carpeta se descomprime igual.
#
# Un .zip cualquiera que te mandes (sin "(carpeta)" en el nombre) se queda
# como .zip: solo se abre lo que salió de una carpeta.

set -uo pipefail

dir="$(xdg-user-dir DOWNLOAD 2>/dev/null || true)"
[[ -n "$dir" ]] || dir="$HOME"
mkdir -p "$dir"

# "Fotos", y si ya existe, "Fotos (1)", "Fotos (2)"… como hace Taildrop con
# los archivos (--conflict=rename).
unique() {
    local candidate="$1" n=1
    while [[ -e "$candidate" ]]; do
        candidate="$1 ($n)"
        n=$((n + 1))
    done
    printf '%s' "$candidate"
}

# Descomprime $1 (el .zip) como la carpeta $2 dentro de Downloads e imprime
# dónde quedó. Si algo falla, el .zip se queda donde está.
unpack() {
    local zip="$1" name="$2" tmp target
    local -a entries

    # Primero a una carpeta escondida en Downloads (mismo disco: mover de ahí
    # es instantáneo). Así nunca ves una carpeta a medio descomprimir.
    tmp="$(mktemp -d "$dir/.taildrop-XXXXXX")" || return 1

    # bsdtar, por defecto, se niega a escribir fuera de la carpeta destino
    # (rutas absolutas, "../", trucos con enlaces): un .zip malicioso no puede
    # tocar nada fuera de tmp.
    if ! bsdtar -xf "$zip" -C "$tmp"; then
        rm -rf -- "$tmp"
        return 1
    fi

    shopt -s nullglob dotglob
    entries=("$tmp"/*)
    shopt -u nullglob dotglob

    target="$(unique "$dir/$name")"

    # Lo normal: adentro viene una sola carpeta ("Fotos/…"), y esa es la que
    # se queda. Si el .zip trae cosas sueltas (lo armó otro programa), la
    # carpeta temporal entera pasa a ser la carpeta.
    if (( ${#entries[@]} == 1 )) && [[ -d "${entries[0]}" ]]; then
        mv -- "${entries[0]}" "$target" && rmdir -- "$tmp" || { rm -rf -- "$tmp"; return 1; }
    else
        mv -- "$tmp" "$target" || { rm -rf -- "$tmp"; return 1; }
    fi

    rm -f -- "$zip"
    printf '%s' "$target"
}

# 2>&1: los errores de la CLI ("file access denied"…) también al registro,
# para que Ajustes te diga qué pasa.
tailscale file get --loop --verbose --conflict=rename "$dir" 2>&1 |
while IFS= read -r line; do
    # La línea puede venir pegada a "waiting for file..." (la CLI lo escribe
    # sin salto de línea): por eso no se ancla al principio.
    if [[ "$line" =~ wrote\ (.*)\ as\ (/.*)\ \(([0-9]+)\ bytes\)$ ]]; then
        name="${BASH_REMATCH[1]}"
        path="${BASH_REMATCH[2]}"
        size="${BASH_REMATCH[3]}"

        # Se mira el nombre ORIGINAL: si ya tenías uno igual, la ruta pudo
        # quedar como "Fotos (carpeta) (1).zip".
        if [[ "$name" =~ ^(.+)\ \(carpeta\)\.zip$ ]]; then
            folder="${BASH_REMATCH[1]}"
            if target="$(unpack "$path" "$folder")"; then
                printf 'unzipped %s as %s (%s bytes)\n' "$folder" "$target" "$size"
            else
                # Primero la línea de siempre (llegó el .zip) y después el
                # aviso, para que la shell lo muestre como error.
                printf '%s\n' "$line"
                printf 'no se pudo descomprimir %s; se queda como .zip\n' "$name"
            fi
            continue
        fi
    fi

    printf '%s\n' "$line"
done
