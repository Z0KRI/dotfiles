#!/usr/bin/env bash
# Monta tu Google Drive como una carpeta más (~/GoogleDrive), al estilo de
# iCloud Drive: lo corre gdrive.service (systemd/ en tus dotfiles), no la shell.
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
# Si cifraste ese archivo (rclone config encryption set), rclone necesita su
# contraseña para arrancar solo. Se la pide al llavero del sistema con
# secret-tool; se guarda una vez con:
#
#     secret-tool store --label="rclone" service rclone-config
#
# Códigos de salida: 78 = falta configurar algo y reintentar no sirve
# (gdrive.service no lo reinicia). Cualquier otro error —casi siempre, que
# todavía no hay red— sí se reintenta.

set -euo pipefail

# Lo que puedes cambiar sin tocar el script: se leen del entorno del servicio
# (systemctl --user edit gdrive.service → Environment=GDRIVE_CACHE_SIZE=20G).
# Si cambias GDRIVE_MOUNT, cambia también GDRIVE_MOUNT en install.sh.
REMOTE="${GDRIVE_REMOTE:-gdrive}"
MOUNT="${GDRIVE_MOUNT:-$HOME/GoogleDrive}"
CACHE_SIZE="${GDRIVE_CACHE_SIZE:-10G}"

readonly EX_CONFIG=78

fail_config() {
    printf 'gdrive: %s\n' "$*" >&2
    exit "$EX_CONFIG"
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
        export RCLONE_PASSWORD_COMMAND="secret-tool lookup service rclone-config"
    fi
elif ! grep -qxF "[$REMOTE]" "$conf"; then
    fail_config "no existe el remoto «$REMOTE» en $conf: ./install.sh --gdrive"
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
