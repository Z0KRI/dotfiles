#!/usr/bin/env bash
# Tus cuentas de Google Drive: verlas, agregar una y desvincularla. Lo corren
# GDriveRepository.qml (Ajustes) y ./install.sh --gdrive.
#
#   list              una línea por cuenta, rápido y sin red:
#                         <remoto> TAB <estado de systemd> TAB <carpeta>
#   info <remoto>     pregunta a Google, ~1 s:
#                         usage TAB {"total":…,"used":…}
#                         email TAB tu@correo.com
#   add <remoto>      abre el navegador para que inicies sesión. Por la entrada
#                     estándar recibe dos líneas, client_id y client_secret;
#                     vacías = los de una cuenta que ya tengas.
#   signin <remoto>   lo mismo con una cuenta que ya está, si Google dejó de
#                     aceptar su permiso.
#   remove <remoto>   la quita de ESTE equipo. No borra nada de tu Drive.
#   start <remoto>    la monta, si se había quedado apagada.
#
# add, signin, remove y start terminan con "ok". Lo que falla sale como
#     error TAB <motivo>
# y el motivo es una palabra; el texto lo pone domain/gdrive/GDrive.qml.
#
# El token y el secreto nunca se imprimen.

set -uo pipefail

fail() {
    printf 'error\t%s\n' "$1"
    exit 1
}

command -v rclone >/dev/null || fail missing

action="${1:-}"
remote="${2:-}"

# El nombre termina en rutas que se borran y en un servicio: solo letras
# minúsculas, números y guiones, siempre "gdrive" o "gdrive-algo".
if [[ "$action" != list && ! "$remote" =~ ^gdrive(-[a-z0-9]+)*$ ]]; then
    fail name
fi

conf="$(rclone config file 2>/dev/null | tail -n1)"
folder="$HOME/GoogleDrive${remote#gdrive}"
unit="gdrive@$remote.service"
bookmarks="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/bookmarks"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/rclone"

# Si rclone.conf está cifrado, su contraseña sale del llavero. Con el llavero
# cerrado no se intenta: abriría una ventana pidiéndola mientras ves Ajustes.
if [[ -f "$conf" && "$(head -n1 "$conf")" == "# Encrypted rclone configuration File" ]]; then
    [[ "$(busctl --user get-property org.freedesktop.secrets \
        /org/freedesktop/secrets/aliases/default \
        org.freedesktop.Secret.Collection Locked 2>/dev/null)" == "b false" ]] || fail locked
    export RCLONE_PASSWORD_COMMAND="secret-tool lookup service rclone-config"
fi

# Solo los remotos "gdrive" y "gdrive-algo": los que gdrive@.service sabe
# montar. Otros que tengas en rclone no son asunto de la shell.
remotes() {
    rclone listremotes </dev/null 2>/dev/null | sed 's/:$//' | grep -E '^gdrive(-[a-z0-9]+)*$'
}

# El valor de la opción $2 del remoto $1. Quien la llama lo guarda en una
# variable o lo compara; no se imprime en la terminal ni en el registro.
option() {
    rclone config show "$1" </dev/null 2>/dev/null \
        | awk -v key="$2" '$1 == key && $2 == "=" { print $3; exit }'
}

connected() {
    [[ -n "$(option "$1" token)" ]]
}

# rclone no tiene un "¿quién soy?" para Drive. Pero sí dice de quién es cada
# cosa, y el dueño de casi todo en Mi unidad eres tú. Sin red, falla pronto.
quick=(--contimeout 6s --timeout 10s --retries 1 --low-level-retries 1)
email_of() {
    rclone lsjson "$1:" -M --max-depth 1 "${quick[@]}" </dev/null 2>/dev/null \
        | grep -oE '"owner":"[^"]+"' | sort | uniq -c | sort -rn | head -n1 | cut -d'"' -f4
}

# ¿Queda algo por subir? rclone lo marca en la ficha de cada archivo.
pending() {
    grep -rqs '"Dirty": *true' "$cache/vfsMeta/$remote"
}

mount_it() {
    systemctl --user daemon-reload
    systemctl --user enable --now "$unit" >/dev/null 2>&1
}

# Corre rclone esperando al navegador, cinco minutos como mucho. Va al fondo y
# con `wait` para que Cancelar (que mata este script) lo mate también a él: si
# no, se quedaría escuchando y el siguiente intento no podría empezar.
child=""
browser() {
    timeout 300 rclone "$@" </dev/null >/dev/null &
    child=$!
    wait "$child"
}

case "$action" in
    list)
        remotes | while read -r name; do
            printf '%s\t%s\t%s\n' "$name" \
                "$(systemctl --user is-active "gdrive@$name.service")" \
                "$HOME/GoogleDrive${name#gdrive}"
        done
        ;;

    info)
        if ! usage="$(rclone about "$remote:" --json "${quick[@]}" </dev/null 2>&1)"; then
            # O Google rechaza el permiso (caducó, lo quitaste) o no hay red.
            grep -qiE 'invalid_grant|empty token|token expired|unauthorized' <<<"$usage" && fail signin
            fail offline
        fi
        printf 'usage\t%s\n' "$(tr -d '\n\t' <<<"$usage")"
        email="$(email_of "$remote")"
        [[ -z "$email" ]] || printf 'email\t%s\n' "$email"
        ;;

    add)
        IFS= read -r id || true
        IFS= read -r secret || true
        connected "$remote" && fail exists

        if [[ -z "$id" && -z "$secret" ]]; then
            for name in $(remotes); do
                id="$(option "$name" client_id)"
                secret="$(option "$name" client_secret)"
                [[ -n "$id" && -n "$secret" ]] && break
            done
        fi
        [[ "$id" == *.apps.googleusercontent.com ]] || fail client
        [[ -n "$secret" ]] || fail secret

        # rclone guarda la cuenta ANTES de abrir el navegador. Si no se
        # termina, se quita: no debe quedar una cuenta a medias en la lista.
        undo() {
            [[ -z "$child" ]] || kill "$child" 2>/dev/null
            rclone config delete "$remote" </dev/null >/dev/null 2>&1
        }
        trap 'undo; exit 130' INT TERM HUP

        # scope=drive es acceso completo a tus archivos de Drive (ver y
        # editar); no alcanza a Gmail ni al resto de tu cuenta.
        browser config create "$remote" drive scope=drive client_id="$id" client_secret="$secret"
        if ! connected "$remote"; then
            undo
            fail cancelled
        fi
        chmod 600 "$conf" 2>/dev/null

        # Google suele elegir solo la cuenta con la que ya entraste: la misma
        # dos veces serían dos carpetas iguales.
        email="$(email_of "$remote")"
        for name in $(remotes); do
            if [[ -n "$email" && "$name" != "$remote" && "$(email_of "$name")" == "$email" ]]; then
                undo
                fail duplicate
            fi
        done
        trap - INT TERM HUP

        # En la barra lateral de Archivos, junto a Documentos y Descargas. GTK
        # lee sus marcadores de aquí: una línea "file://ruta Nombre".
        mkdir -p "$(dirname "$bookmarks")"
        grep -qE "^file://$folder( |$)" "$bookmarks" 2>/dev/null \
            || printf 'file://%s Google Drive%s\n' "$folder" "$(sed -E 's/^gdrive-?//; s/(.+)/ (\1)/' <<<"$remote")" >> "$bookmarks"

        mount_it || fail mount
        echo ok
        ;;

    signin)
        trap '[[ -z "$child" ]] || kill "$child" 2>/dev/null; exit 130' INT TERM HUP
        browser config reconnect "$remote:" --auto-confirm || fail cancelled
        rclone about "$remote:" "${quick[@]}" </dev/null >/dev/null 2>&1 || fail cancelled
        systemctl --user restart "$unit" || fail mount
        echo ok
        ;;

    start)
        mount_it || fail mount
        echo ok
        ;;

    remove)
        remotes | grep -qxF "$remote" || fail unknown

        # Con algo por subir no se quita: esos cambios solo están aquí.
        pending && fail pending
        systemctl --user disable --now "$unit" >/dev/null 2>&1
        # Otra vez, ya parado: pudiste guardar algo hace un instante.
        if pending; then
            mount_it
            fail pending
        fi

        # Borra el token de este equipo. No se lo pide a Google (disconnect):
        # eso también dejaría fuera a tus otros equipos.
        if ! rclone config delete "$remote" </dev/null >/dev/null 2>&1; then
            mount_it
            fail delete
        fi

        # Las copias que se bajaron al abrirlas; el original está en Drive.
        rm -rf -- "${cache:?}/vfs/$remote" "${cache:?}/vfsMeta/$remote"
        [[ ! -f "$bookmarks" ]] || sed -i -E "\|^file://$folder( .*)?\$|d" "$bookmarks"
        echo ok
        ;;

    *)
        fail action
        ;;
esac
