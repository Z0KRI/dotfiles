#!/usr/bin/env bash
# Monta una cuenta de Google Drive como una carpeta más, al estilo de iCloud
# Drive: lo corre gdrive@.service (systemd/ en tus dotfiles), no la shell.
#
#   gdrive-mount.sh <remoto> mount|link|unlink
#
# DÓNDE QUEDA. Se monta en una ruta oculta (~/.local/share/gdrive/<remoto>) y
# lo que tú abres es un enlace: ~/GoogleDrive para el remoto "gdrive",
# ~/GoogleDrive-trabajo para "gdrive-trabajo". ¿Por qué no montarlo directo?
# Porque Nautilus trata cualquier montaje visible de tu carpeta personal como
# una USB: lo repite en la barra lateral con un botón de expulsar, y un clic
# ahí te deja la carpeta vacía. Lo que está bajo una carpeta con punto, no.
#
# Cómo funciona por dentro: rclone habla con la API de Drive y presenta el
# resultado como un sistema de archivos (FUSE). Nautilus, la terminal y
# cualquier app ven una carpeta normal. Con --vfs-cache-mode full:
#
#   - Abrir un archivo lo descarga y lo deja en la caché (~/.cache/rclone).
#     La segunda vez ya es local.
#   - Guardar escribe primero en la caché y rclone lo sube por detrás.
#   - Lo que no has abierto no ocupa disco: solo se ve su nombre.
#
# CREDENCIALES. Este script no sabe tu contraseña de Google ni la pide nunca.
# Lo que existe es un token que Google le dio a rclone cuando iniciaste sesión
# en el navegador, guardado en ~/.config/rclone/rclone.conf. Ese archivo NO
# vive en los dotfiles (está en .gitignore por si acaso): cada equipo inicia
# sesión por su cuenta con ./install.sh --gdrive.
#
# Cifrar ese archivo es opcional (te lo pregunta ./install.sh --gdrive). Si lo
# cifraste, rclone necesita su contraseña para arrancar solo: se la pide al
# llavero del sistema con secret-tool. Aquí nunca se imprime.
#
# Códigos de salida: 78 = falta configurar algo y reintentar no sirve
# (gdrive@.service no lo reinicia). Cualquier otro error —casi siempre, que
# todavía no hay red— sí se reintenta.

set -euo pipefail

# Lo que puedes cambiar sin tocar el script: se leen del entorno del servicio
# (systemctl --user edit gdrive@gdrive → Environment=GDRIVE_CACHE_SIZE=20G).
REMOTE="${1:-gdrive}"
ACTION="${2:-mount}"
MOUNT="$HOME/.local/share/gdrive/$REMOTE"
# "gdrive" → GoogleDrive, "gdrive-trabajo" → GoogleDrive-trabajo.
LINK="$HOME/GoogleDrive${REMOTE#gdrive}"
CACHE_SIZE="${GDRIVE_CACHE_SIZE:-10G}"

readonly EX_CONFIG=78

fail_config() {
    printf 'gdrive: %s\n' "$*" >&2
    exit "$EX_CONFIG"
}

# ¿El enlace es nuestro? Nunca se toca uno que apunte a otro lado.
our_link() {
    [[ -L "$LINK" && "$(readlink "$LINK")" == "$MOUNT" ]]
}

if [[ "$ACTION" == unlink ]]; then
    if our_link; then rm -- "$LINK"; fi
    exit 0
fi

# Si en el lugar del enlace hay una carpeta de verdad (así era antes), se quita
# solo si está VACÍA: rmdir se niega a borrar una con archivos.
if [[ -d "$LINK" && ! -L "$LINK" ]]; then
    rmdir -- "$LINK" 2>/dev/null \
        || fail_config "$LINK tiene archivos que no están en Drive: muévelos a otro lado y vuelve a encenderlo"
elif [[ -e "$LINK" || -L "$LINK" ]] && ! our_link; then
    fail_config "$LINK ya existe y no es de Google Drive: muévelo o cámbiale el nombre"
fi

if [[ "$ACTION" == link ]]; then
    our_link || ln -s -- "$MOUNT" "$LINK"
    exit 0
fi

# ¿Está abierto el llavero? Se pregunta por D-Bus en vez de probar con
# secret-tool, que con el llavero cerrado abre una ventana pidiendo contraseña.
keyring_open() {
    [[ "$(busctl --user get-property org.freedesktop.secrets \
        /org/freedesktop/secrets/aliases/default \
        org.freedesktop.Secret.Collection Locked 2>/dev/null)" == "b false" ]]
}

command -v rclone >/dev/null     || fail_config "falta rclone (./install.sh --gdrive)"
command -v fusermount3 >/dev/null || fail_config "falta fuse3 (./install.sh --gdrive)"

# `rclone config file` imprime una línea de título y luego la ruta.
conf="$(rclone config file 2>/dev/null | tail -n1)"
[[ -f "$conf" ]] || fail_config "no hay $conf: conecta tu cuenta con ./install.sh --gdrive"

# Un rclone.conf cifrado empieza con esta línea; el resto es ilegible.
if [[ "$(head -n1 "$conf")" == "# Encrypted rclone configuration File" ]]; then
    if [[ -z "${RCLONE_PASSWORD_COMMAND:-}" && -z "${RCLONE_CONFIG_PASS:-}" ]]; then
        command -v secret-tool >/dev/null \
            || fail_config "rclone.conf está cifrado y falta secret-tool (libsecret) para leer su contraseña"

        # Al iniciar sesión este servicio puede ganarle al llavero, que GDM abre
        # con tu contraseña. Se le espera un minuto (menos que TimeoutStartSec).
        # Si entraste con huella sigue cerrado: se sale con 1, no con 78, para
        # que systemd insista y Drive se monte en cuanto lo abras.
        for (( i = 0; i < 60; i++ )); do
            keyring_open && break
            sleep 1
        done
        if ! keyring_open; then
            echo "gdrive: el llavero sigue cerrado; se reintenta" >&2
            exit 1
        fi

        secret-tool lookup service rclone-config >/dev/null \
            || fail_config "rclone.conf está cifrado y su contraseña no está en el llavero. Bórralo y conecta otra vez: ./install.sh --gdrive"
        export RCLONE_PASSWORD_COMMAND="secret-tool lookup service rclone-config"
    fi
# Que exista [gdrive] no basta: rclone lo escribe antes de abrir el navegador, y
# si cancelaste el inicio de sesión quedó sin token. Reintentar no lo arregla.
# awk solo contesta sí o no; el token no se imprime.
elif ! awk -v section="[$REMOTE]" '
        /^\[/ { inside = ($0 == section); next }
        inside && $1 == "token" && $2 == "=" && NF > 2 { found = 1 }
        END { exit !found }' "$conf"; then
    fail_config "la cuenta «$REMOTE» no está conectada en $conf: ./install.sh --gdrive"
fi

mkdir -p "$MOUNT"

# Si rclone murió de golpe (kill -9, se fue la luz), la carpeta queda como un
# montaje muerto: "Transport endpoint is not connected". Se suelta antes de
# volver a montar. Si no había nada montado, falla y no pasa nada.
fusermount3 -uz "$MOUNT" 2>/dev/null || true

# exec: rclone REEMPLAZA a este script, con su mismo PID. Así systemd recibe de
# rclone el aviso de "ya quedó montado" (Type=notify) y le manda a él la señal
# de parar, no a un bash intermedio.
#
#   --vfs-cache-max-size   tope de la caché; al llenarse borra lo menos usado
#                          (lo que está en la nube no se pierde)
#   --vfs-cache-max-age    lo que no abras en 30 días sale de la caché
#   --poll-interval        cada minuto pregunta a Drive qué cambió en otros
#                          dispositivos; por eso el listado de carpetas se
#                          puede recordar mucho tiempo (--dir-cache-time)
#   --vfs-write-back       espera 5 s tras cerrar un archivo antes de subirlo,
#                          para no subir cada guardado intermedio
exec rclone mount "$REMOTE:" "$MOUNT" \
    --vfs-cache-mode full \
    --vfs-cache-max-size "$CACHE_SIZE" \
    --vfs-cache-max-age 720h \
    --vfs-write-back 5s \
    --dir-cache-time 24h \
    --poll-interval 1m \
    --log-level INFO
