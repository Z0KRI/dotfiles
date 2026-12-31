#!/usr/bin/env bash
#
# Instala los dotfiles en Arch Linux: paquetes, enlaces, fuentes y servicios.
# Se puede correr las veces que quieras: lo que ya está, lo deja.
#
#   ./install.sh               todo: paquetes + enlaces + servicios
#   ./install.sh --links       solo los enlaces y la fuente (no usa sudo)
#   ./install.sh --check       solo revisa qué falta; no cambia nada
#   ./install.sh --missing     solo lo que falta (paquetes y plugins), uno por línea (lo usa update.sh)
#   ./install.sh --hyprglass   solo el plugin del vidrio en vivo: compilar y cargar (lo sugiere Ajustes)
#   ./install.sh --charge-limit solo el tope de carga de la MacBook 12" 2017 (Ajustes › Batería › Carga optimizada)
#   ./install.sh --mac-sleep   solo la suspensión de la MacBook 12" 2017 (que despierte, y que no se despierte sola)
#   ./install.sh --blueferry   además instala o actualiza BlueFerry (iPhone)
#   ./install.sh --calls       además prepara las llamadas del iPhone (oFono)
#   ./install.sh --airpods     además LibrePods (AirPods); te pregunta por el modo Apple
#   ./install.sh --taildrop    además enciende Taildrop (tu AirDrop) e inicia sesión en Tailscale
#   ./install.sh --gdrive      además conecta tu Google Drive como carpeta (~/GoogleDrive), al estilo de iCloud
#   ./install.sh --glass       enciende Liquid Glass aunque el equipo sea modesto (por defecto ahí va apagado)
#
# Las opciones se combinan: ./install.sh --blueferry --airpods --taildrop
#
# Cada paquete está aquí porque un archivo concreto lo usa; el comentario dice
# cuál. Si quitas algo de la config, quita su paquete; si agregas, agrégalo.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
BACKUP="$HOME/.dotfiles_backup/$(date +%Y%m%d_%H%M%S)"
BLUEFERRY_SRC="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/blueferry"
# El commit de BlueFerry que se instaló desde aquí la última vez, y el drop-in
# de bluetooth.service que trae su paquete.
BLUEFERRY_BUILT="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/blueferry.built"
BLUEFERRY_DROPIN=/usr/lib/systemd/system/bluetooth.service.d/blueferry.conf

# Versiones mínimas: la config de Hyprland es Lua (0.56+) y la shell usa
# Quickshell.Networking y hasFullscreen de los workspaces (0.3+).
MIN_HYPRLAND="0.56"
MIN_QUICKSHELL="0.3"


# ── Paquetes ──────────────────────────────────────────────────────────

# Repos oficiales.
PACKAGES=(
    # Compositor y sesión
    hyprland                      # hypr/hyprland.lua (config Lua, 0.56+)
    xdg-desktop-portal-hyprland   # capturas y compartir pantalla en las apps
    xdg-desktop-portal-gtk        # el portal de "Settings": las apps leen modo claro/oscuro
    mate-polkit                   # respaldo: la ventana de la contraseña es la shell (modules/polkit)
    xdg-user-dirs                 # xdg-user-dir PICTURES (capturas en Imágenes/Capturas)

    # La shell
    quickshell                    # quickshell/ (qs)
    hyprsunset                    # brillo y luz nocturna (HyprsunsetRepository, autostart)
    grim                          # capturas (CaptureRepository)
    slurp                         # captura de zona (CaptureRepository)
    wl-clipboard                  # wl-copy (capturas) y wl-paste (cliphist)
    cliphist                      # historial del portapapeles (autostart con quickshell/data/clipboard/store.sh)
    plocate                       # Spotlight › Archivos (FileRepository)
    xdg-utils                     # xdg-open: Spotlight abre páginas y archivos (OpenerRepository)
    hyprpicker                    # selector de color (Centro de control)
    libnotify                     # notify-send: el aviso de que hay actualización (UpdateRepository)
    glib2                         # gsettings (modo oscuro, ColorSchemeRepository) y gdbus (CallsRepository)
    gsettings-desktop-schemas     # el esquema org.gnome.desktop.interface que usa gsettings
    pciutils                      # lspci: la gráfica en "Acerca de" (SystemInfoRepository)
    cava                          # las barras de la música en la isla, con el audio de verdad (SpectrumRepository)
    qt6-multimedia                # la carátula en movimiento: el video en la isla (MotionVideo)
    qt6-multimedia-ffmpeg         # el motor de video de QtMultimedia
    ffmpeg                        # baja y achica la carátula en movimiento (data/media/motion-art.py)

    # Liquid glass EN VIVO (hypr/theme/config/glass.lua): el plugin hyprglass.
    # hyprpm ya no viene con hyprland, y compila el plugin contra tu versión
    # con estas herramientas. Sin él, la shell usa el vidrio con foto (no se
    # mueve). El plugin en sí lo pone install_hyprglass.
    hyprpm                        # hyprpm add/enable/reload (autostart en hyprland.lua)
    base-devel                    # make, gcc: compilar el plugin y caps-caret (data/input/caps-caret.sh)
    git                           # hyprpm clona el plugin y los headers de Hyprland
    cmake                         # los headers de Hyprland (hyprpm update)
    meson                         # los headers de Hyprland (hyprpm update)
    cpio                          # hyprpm update
    glaze                         # headers de Hyprland: los incluye el plugin
    hyprland-protocols            # headers de Hyprland: los incluye el plugin

    # Servicios que la shell lee directo (sin comandos de por medio)
    pipewire                      # Quickshell.Services.Pipewire (volumen, micrófono)
    pipewire-pulse                # apps que hablan PulseAudio, y pavucontrol
    wireplumber                   # wpctl (teclas de volumen en keybindings.lua)
    networkmanager                # Quickshell.Networking (Wi-Fi)
    bluez                         # Quickshell.Bluetooth
    bluez-utils                   # bluetoothctl, por si quieres emparejar desde la terminal
    python-gobject                # el agente que enseña el código al emparejar (data/bluetooth/pair-agent.py) y caps-focus.py
    at-spi2-core                  # accesibilidad: dónde está el cursor de texto en Code y en los popovers de GTK, para Bloq Mayús (data/input/caps-focus.py)
    hunspell                      # la autocorrección (data/input/autocorrect.c): qué palabras existen
    hunspell-es_mx                # su diccionario de español
    hunspell-en_us                # su diccionario de inglés
    wayland                       # wayland-scanner y libwayland: compilar el indicador de Bloq Mayús (data/input/caps-caret.c)
    cairo                         # dibuja la pastilla de Bloq Mayús bajo el cursor de texto (caps-caret.c)
    pango                         # el glifo ⇪ de esa pastilla, con la fuente de SF Symbols (caps-caret.c)
    upower                        # batería del teclado y del mouse Bluetooth (UPowerRepository)
    accountsservice               # Ajustes › Usuarios y grupos: crear, borrar y contraseñas (data/users/users.py)
    polkit                        # pkexec: Ajustes › Teclado cambia las opciones de hid_apple
    power-profiles-daemon         # powerprofilesctl: Ajustes › Batería › Modo de bajo consumo

    # Apps de programs.lua
    nautilus                      # fileManager

    # Fuentes de Theme.qml (la de íconos, SF Symbols, va en fonts/)
    adwaita-fonts                 # Theme.font.ui = "Adwaita Sans"
    ttf-jetbrains-mono-nerd       # Theme.font.mono / iconNerd
    fontconfig                    # fc-cache

    # Lo que abren los botones "Configuración avanzada…" y el reloj.
    # Si no están, el botón simplemente no aparece.
    nm-connection-editor          # WifiControl.settingsApp
    blueman                       # BluetoothControl.settingsApp (blueman-manager)
    pavucontrol                   # Audio.settingsApp
    gnome-calendar                # Clock.calendarApp
)

# AUR (necesita paru o yay).
AUR_PACKAGES=(
    warp-terminal                 # programs.lua: terminal
)

# power-profiles-daemon, TLP y auto-cpufreq manejan lo mismo y se pelean (TLP
# hasta pide desinstalarlo). Si ya usas uno de los otros, se respeta: no se
# instala, y en Ajustes › Batería el modo de bajo consumo dice qué falta.
if pacman -Q tlp >/dev/null 2>&1 || pacman -Q auto-cpufreq >/dev/null 2>&1; then
    kept=()
    for package in "${PACKAGES[@]}"; do
        [[ "$package" == power-profiles-daemon ]] || kept+=("$package")
    done
    PACKAGES=("${kept[@]}")
    unset kept package
fi

# Para compilar BlueFerry (--blueferry).
BLUEFERRY_BUILD=(base-devel git python)

# LibrePods (--airpods), del AUR: modos de ruido, detección de conversación y
# batería de cada AirPod. Es la versión nueva (Rust); la shell la arranca sola
# y la maneja desde su ícono de bandeja (data/airpods/LibrePodsRepository.qml).
AIRPODS_AUR=librepods-rust-git

# Modo Apple (--airpods, solo si dices que sí): tu PC se presenta ante las
# AirPods como un aparato de Apple, el "DeviceID" del perfil DID de Bluetooth.
# Los AirPods guardan algunas funciones para Apple, y LibrePods las necesita
# así ("VendorID spoofing"). NO es la MAC: tu dirección Bluetooth no cambia.
BT_CONF=/etc/bluetooth/main.conf
APPLE_DEVICE_ID="bluetooth:004C:0000:0000"
APPLE_MARK="# dotfiles: modo Apple para los AirPods (./install.sh --airpods)"

# El plugin del vidrio en vivo y la rama de respaldo, para cuando hyprpm no
# reconoce tu versión de Hyprland (la de main va por delante).
HYPRGLASS_URL=https://github.com/hyprnux/hyprglass
HYPRGLASS_FALLBACK=origin/hyprland-0.56

# Taildrop (--taildrop): mandar archivos entre tus dispositivos de Tailscale.
# `script` (util-linux) y `journalctl` (systemd) también se usan, pero vienen
# en la base de Arch.
TAILDROP_PACKAGES=(
    tailscale                     # tailscaled + la CLI (data/taildrop/TaildropRepository.qml, systemd/taildrop.service)
    python-nautilus               # clic derecho › Enviar con Tailscale (nautilus/taildrop.py)
    libarchive                    # bsdtar: comprime y descomprime las carpetas (data/taildrop/taildrop-*.sh)
)

# Google Drive (--gdrive): tu Drive montado como carpeta, al estilo de iCloud.
GDRIVE_PACKAGES=(
    rclone                        # habla con Drive y lo monta (data/gdrive/gdrive-mount.sh, systemd/gdrive@.service)
    fuse3                         # fusermount3: montar sin ser root (data/gdrive/gdrive-mount.sh)
    libsecret                     # secret-tool: la contraseña de rclone.conf, si lo cifras (data/gdrive/gdrive-mount.sh)
    gnome-keyring                 # el llavero que guarda esa contraseña; GDM lo abre al iniciar sesión
)

# Los dos van también en la lista principal: así llegan solos al actualizar, y
# lo que la shell enseña (Cuentas de internet, Enviar con Tailscale) funciona en
# cualquier equipo. --taildrop y --gdrive hacen lo que no puede hacer un
# paquete: encender el servicio e iniciar sesión con tu cuenta.
PACKAGES+=("${TAILDROP_PACKAGES[@]}" "${GDRIVE_PACKAGES[@]}")

# La primera cuenta: su remoto en rclone.conf, su servicio y la carpeta que
# abres (la que calcula data/gdrive/gdrive-mount.sh para ese nombre).
GDRIVE_REMOTE=gdrive
GDRIVE_UNIT="gdrive@$GDRIVE_REMOTE.service"
GDRIVE_MOUNT="$HOME/GoogleDrive"
GDRIVE_ACCOUNTS="$DOTFILES/quickshell/data/gdrive/gdrive-accounts.sh"
GDRIVE_GUIDE="$DOTFILES/quickshell/data/gdrive/guia.html"


# ── Utilidades ────────────────────────────────────────────────────────

say()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m !\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m ✗\033[0m %s\n' "$*" >&2; exit 1; }

# Pregunta de sí o no; si solo das Enter, es que no. Sin terminal (lo corre
# otro script) también es que no: nada de sistema se cambia sin preguntarte.
ask() {
    local answer=""
    [[ -t 0 ]] || return 1
    read -r -p "$(printf '\033[1;35m ?\033[0m %s [s/N] ' "$*")" answer || true
    [[ "$answer" =~ ^[sSyY] ]]
}

# Instalar de los repos. La PRIMERA vez en cada corrida va con -Syu: instalar
# contra una base de paquetes vieja es lo que dio los 404 al compilar
# BlueFerry, y en Arch no se actualiza "a medias".
SYNCED=false
pacman_install() {
    if $SYNCED; then
        sudo pacman -S --needed "$@"
    else
        sudo pacman -Syu --needed "$@"
        SYNCED=true
    fi
}

# Qué paquetes faltan. `pacman -T` revisa dependencias, no nombres exactos:
# si tienes hyprland-git o quickshell-git (que "proveen" hyprland y
# quickshell), cuentan como instalados y no se pisan.
missing_packages() {
    pacman -T "$@" 2>/dev/null || true
}

aur_helper() {
    command -v paru 2>/dev/null || command -v yay 2>/dev/null || true
}

# ¿Ya existe el índice de plocate? Se le pregunta a plocate y no al archivo:
# /var/lib/plocate es de root y del grupo plocate, y tu usuario puede no
# tener permiso ni para ver si está. plocate sí (es setgid plocate). Toda
# ruta contiene "/", así que con un índice cualquiera encuentra algo.
plocate_ready() {
    command -v plocate >/dev/null && plocate -l 1 -- / >/dev/null 2>&1
}

# La versión x.y.z del comando `tailscale` y la de tailscaled. Distintas =
# pacman actualizó Tailscale y el demonio sigue corriendo el binario viejo
# (la CLI lo avisa: 'client version "…" != tailscaled server version "…"').
tailscale_stale() {
    local client daemon
    client="$(tailscale version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    daemon="$(tailscale version --daemon 2>/dev/null | sed -n 's/^Daemon: //p' \
              | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    [[ -n "$client" && -n "$daemon" && "$client" != "$daemon" ]]
}

# A quién deja tailscaled operarlo sin sudo (vacío = solo a root). Taildrop
# lo necesita: recibir y mandar son operaciones de "escritura".
tailscale_operator() {
    tailscale debug prefs 2>/dev/null \
        | sed -n 's/.*"OperatorUser": *"\([^"]*\)".*/\1/p' | head -n1 || true
}

# Running, NeedsLogin, Stopped…
tailscale_state() {
    tailscale status --json 2>/dev/null \
        | sed -n 's/.*"BackendState": *"\([^"]*\)".*/\1/p' | head -n1 || true
}

# Justo después de (re)arrancar tailscaled, pasa unos segundos en NoState o
# Starting antes de volver a Running. Se espera hasta 15 s a que se asiente,
# para no decir "no está conectado" por haberle preguntado demasiado pronto.
tailscale_settle() {
    local i state
    for i in $(seq 15); do
        state="$(tailscale_state)"
        case "$state" in
            ""|NoState|Starting) sleep 1 ;;
            *) break ;;
        esac
    done
}

# ¿Está tailscaled corriendo y con su socket abierto? Se le dan hasta 15 s:
# justo después de arrancar, el servicio ya está "activo" pero el socket
# todavía no existe, y cualquier `tailscale …` falla con "no such file".
tailscale_daemon_up() {
    local i
    for i in $(seq 15); do
        if systemctl is-active --quiet tailscaled.service \
            && [[ -S /run/tailscale/tailscaled.sock ]]; then
            return 0
        fi
        sleep 1
    done
    return 1
}

# El kernel que corre ya no tiene sus módulos en disco: pacman actualizó el
# kernel (con el -Syu de este mismo script, por ejemplo) y falta reiniciar.
# Mientras tanto no se puede cargar ningún módulo nuevo, como `tun`, que es
# la interfaz de red que crea tailscaled.
kernel_needs_reboot() {
    [[ ! -d "/usr/lib/modules/$(uname -r)" ]]
}

# Por qué no arrancó tailscaled, en palabras.
tailscale_daemon_why() {
    if kernel_needs_reboot; then
        warn "se actualizó el kernel y el que corre ($(uname -r)) ya no tiene sus módulos:"
        warn "tailscaled no puede crear su interfaz de red (tun). Reinicia y vuelve a correr:"
        warn "    ./install.sh --taildrop"
        return
    fi
    warn "tailscaled no arrancó. Lo último que dijo:"
    sudo journalctl -u tailscaled.service -b -n 15 --no-pager -o cat 2>/dev/null \
        | sed 's/^/       /' || true
    warn "cuando lo arregles, vuelve a correr: ./install.sh --taildrop"
}

# El estado en palabras, con lo que hay que hacer. Vacío = conectado.
tailscale_state_problem() {
    case "$1" in
        Running) ;;
        NeedsLogin|NeedsMachineAuth)
            echo "Tailscale espera que inicies sesión ($1): tailscale up   (te da un enlace)" ;;
        Stopped) echo "Tailscale está apagado (Stopped): tailscale up" ;;
        NoState|Starting) echo "Tailscale sigue conectando ($1); revisa en unos segundos: tailscale status" ;;
        "") echo "tailscaled no contestó; revisa: tailscale status" ;;
        *) echo "Tailscale no está conectado ($1): tailscale status" ;;
    esac
}

# "0.56.2" >= "0.56"
version_ge() {
    [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]
}

backup() {
    local path="$1"
    local rel="${path#"$HOME"/}"
    mkdir -p "$BACKUP/$(dirname "$rel")"
    mv "$path" "$BACKUP/$rel"
    warn "respaldo: $path → $BACKUP/$rel"
}

# Enlace simbólico idempotente: si ya apunta ahí, no hace nada; si hay algo
# que no es nuestro enlace, lo respalda antes de reemplazarlo.
link() {
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")"

    if [[ -L "$dest" && "$(readlink -f "$dest")" == "$(readlink -f "$src")" ]]; then
        ok "$dest"
        return
    fi

    if [[ -L "$dest" ]]; then
        rm "$dest"
    elif [[ -e "$dest" ]]; then
        backup "$dest"
    fi

    ln -s "$src" "$dest"
    ok "$dest → $src"
}

# Los perfiles de máquina (hypr/hosts/<hostname>.lua) no van en git. Si antes
# ~/.config/hypr apuntaba a OTRA copia de los dotfiles, se traen de allá para
# no perderlos al cambiar de carpeta.
migrate_hosts() {
    local current="$CONFIG/hypr"
    [[ -L "$current" ]] || return 0

    local old
    old="$(readlink -f "$current")"
    [[ "$old" == "$(readlink -f "$DOTFILES/hypr")" ]] && return 0
    [[ -d "$old/hosts" ]] || return 0

    local f name
    for f in "$old"/hosts/*.lua; do
        [[ -e "$f" ]] || continue
        name="$(basename "$f")"
        [[ "$name" == "init.lua" || "$name" == "default.lua" ]] && continue
        if [[ ! -e "$DOTFILES/hypr/hosts/$name" ]]; then
            cp "$f" "$DOTFILES/hypr/hosts/$name"
            ok "perfil de máquina copiado: hosts/$name (desde $old)"
        fi
    done
}


# ── Pasos ─────────────────────────────────────────────────────────────

install_packages() {
    say "Paquetes de los repos oficiales"
    local missing
    mapfile -t missing < <(missing_packages "${PACKAGES[@]}")
    if (( ${#missing[@]} )); then
        say "Faltan: ${missing[*]}"
        pacman_install "${missing[@]}"
    else
        ok "todos instalados"
    fi

    say "Paquetes del AUR"
    mapfile -t missing < <(missing_packages "${AUR_PACKAGES[@]}")
    if (( ${#missing[@]} == 0 )); then
        ok "todos instalados"
    else
        local helper
        helper="$(aur_helper)"
        if [[ -n "$helper" ]]; then
            "$helper" -S --needed "${missing[@]}"
        else
            warn "faltan ${missing[*]} y no hay paru ni yay. Instálalos a mano,"
            warn "o cambia la terminal en hypr/theme/config/programs.lua."
        fi
    fi
}

install_links() {
    say "Enlaces"
    migrate_hosts
    link "$DOTFILES/hypr"       "$CONFIG/hypr"
    link "$DOTFILES/quickshell" "$CONFIG/quickshell"

    # El .desktop de Ajustes: así Spotlight lo encuentra (y el menú de apps).
    local desktop
    for desktop in "$DOTFILES"/applications/*.desktop; do
        link "$desktop" "$DATA/applications/$(basename "$desktop")"
    done

    # Taildrop: el servicio que recibe (de usuario) y la opción de Nautilus.
    # Se enlazan siempre —no estorban—; los enciende ./install.sh --taildrop.
    link "$DOTFILES/systemd/taildrop.service" "$CONFIG/systemd/user/taildrop.service"
    link "$DOTFILES/nautilus/taildrop.py"     "$DATA/nautilus-python/extensions/taildrop.py"

    # Google Drive: igual, se enlaza siempre y lo enciende ./install.sh --gdrive.
    # A diferencia de taildrop.service, aquí NO se reinicia al enlazar:
    # reiniciarlo desmonta la carpeta, y eso le cierra los archivos a lo que
    # los tenga abiertos. Los cambios al servicio entran en tu próxima sesión.
    gdrive_migrate
    link "$DOTFILES/systemd/gdrive@.service"  "$CONFIG/systemd/user/gdrive@.service"

    # Audio. PipeWire es todo nuestro: la carpeta completa (quantum fijo).
    # WirePlumber no: BlueFerry deja sus fragmentos (51-bluez-ofono.conf,
    # 99-blueferry-keep-phone-audio.conf) en la misma carpeta, así que ahí se
    # enlaza archivo por archivo y la carpeta sigue siendo real. Se aplican
    # al reiniciar el audio (o la sesión), no al enlazarlos.
    link "$DOTFILES/pipewire" "$CONFIG/pipewire"
    local wp_conf
    for wp_conf in "$DOTFILES"/wireplumber/wireplumber.conf.d/*.conf; do
        link "$wp_conf" "$CONFIG/wireplumber/wireplumber.conf.d/$(basename "$wp_conf")"
    done
    systemctl --user daemon-reload 2>/dev/null || true
    # Si el receptor de Taildrop ya corría, que tome los cambios (try-restart
    # no lo arranca si estaba apagado).
    systemctl --user try-restart taildrop.service 2>/dev/null || true

    say "Fuente de íconos (SF Symbols)"
    local font
    for font in "$DOTFILES"/fonts/*.ttf; do
        link "$font" "$DATA/fonts/dotfiles/$(basename "$font")"
    done
    # Una fuente que ya no está en fonts/ (lucide, antes de SF) deja su enlace
    # roto: se quita para que fontconfig no la siga buscando.
    find "$DATA/fonts/dotfiles" -maxdepth 1 -xtype l -delete 2>/dev/null || true
    if command -v fc-cache >/dev/null; then
        fc-cache -f "$DATA/fonts" >/dev/null && ok "caché de fuentes al día"
    else
        warn "no hay fc-cache (fontconfig): la fuente se verá al reiniciar sesión"
    fi

    if command -v python3 >/dev/null; then
        say "Code (Bloq Mayús bajo el cursor)"
        code_accessibility
    fi
}

# Code (y Code - OSS, VSCodium) solo dice dónde está su cursor de texto por
# accesibilidad con "editor.accessibilitySupport": "on"; sin eso, el
# indicador de Bloq Mayús no sale en Code (quickshell/data/input/caps-focus.py).
# Su settings.json no es de los dotfiles: es tuyo. Por eso solo se AGREGA la
# clave si falta (con copia del archivo antes) y nunca se cambia si ya está,
# tenga el valor que tenga. El archivo admite comentarios (//, /* */): no se
# lee como JSON, se recorre a mano para encontrar dónde cerrar.
code_accessibility() {
    local dir
    for dir in "Code" "Code - OSS" "VSCodium"; do
        [[ -d "$CONFIG/$dir" ]] || continue
        local settings="$CONFIG/$dir/User/settings.json" result
        result="$(python3 - "$settings" "$BACKUP/$dir-settings.json" <<'EOF'
import os, re, shutil, sys

path, backup = sys.argv[1], sys.argv[2]
KEY = "editor.accessibilitySupport"

if not os.path.exists(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write('{\n    "%s": "on"\n}\n' % KEY)
    print("creado")
    sys.exit()

text = open(path).read()

# Recorrer el texto saltándose textos y comentarios: las posiciones de lo que
# es JSON de verdad, y las claves que hay.
code = []           # índices de caracteres que no son comentario ni espacio
keys = {}
i, n = 0, len(text)
while i < n:
    c = text[i]
    if c == '"':
        j = i + 1
        while j < n and text[j] != '"':
            j += 2 if text[j] == "\\" else 1
        literal = text[i + 1:j]
        rest = text[j + 1:].lstrip()
        if rest.startswith(":"):
            m = re.match(r'\s*:\s*("([^"\\]|\\.)*"|[^,}\s]+)', text[j + 1:])
            keys[literal] = m.group(1) if m else ""
        code.append(i)
        code.append(j)
        i = j + 1
    elif text.startswith("//", i):
        i = text.find("\n", i)
        i = n if i < 0 else i
    elif text.startswith("/*", i):
        i = text.find("*/", i + 2)
        i = n if i < 0 else i + 2
    else:
        if not c.isspace():
            code.append(i)
        i += 1

if KEY in keys:
    print("ya:" + keys[KEY].strip('"'))
    sys.exit()

if not code or text[code[-1]] != "}":
    print("raro")
    sys.exit()

close = code[-1]
previous = text[code[-2]] if len(code) > 1 else "{"
comma = "" if previous in "{," else ","
# La coma va justo después de lo último que había, no después de un
# comentario que viniera detrás.
after = code[-2] + 1 if len(code) > 1 else close
os.makedirs(os.path.dirname(backup), exist_ok=True)
shutil.copy2(path, backup)
new = text[:after] + comma + text[after:close].rstrip() + '\n    "%s": "on"\n' % KEY + text[close:]
with open(path, "w") as f:
    f.write(new)
print("agregado")
EOF
)"
        case "$result" in
            creado)   ok "$dir: settings.json con accesibilidad (Bloq Mayús en Code)" ;;
            agregado) ok "$dir: accesibilidad encendida en settings.json (copia en $BACKUP)" ;;
            ya:on)    ok "$dir: accesibilidad encendida" ;;
            ya:*)     warn "$dir: \"editor.accessibilitySupport\" está en \"${result#ya:}\" (se deja como lo tienes): con \"on\" sale Bloq Mayús en Code" ;;
            *)        warn "$dir: no entendí settings.json; agrega a mano \"editor.accessibilitySupport\": \"on\"" ;;
        esac
    done
}

# ── Tope de carga en las MacBook ──────────────────────────────────────
#
# Ajustes › Batería › Carga optimizada necesita poner un límite, y en estas
# MacBook vive en el chip de Apple: Linux no lo ofrece en /sys. Lo cambia
# quickshell/data/power/charge-limit.py, que la shell llama como root. Por eso
# se copia fuera de tu carpeta (de root: nadie más lo puede editar) y una regla
# de polkit deja usarlo sin contraseña.
#
# Para quitarlo:
#   sudo /usr/local/lib/dotfiles/charge-limit 100
#   sudo rm /usr/local/lib/dotfiles/charge-limit /var/lib/dotfiles/charge-limit \
#           /etc/polkit-1/rules.d/49-dotfiles-charge-limit.rules
CHARGE_LIMIT=/usr/local/lib/dotfiles/charge-limit

# Los mismos modelos que acepta el programa (MODELOS).
limit_machine() {
    local model
    model="$(cat /sys/class/dmi/id/product_name 2>/dev/null)" || return 1
    [[ "$model" == "MacBook10,1" ]]
}

install_charge_limit() {
    local rule=/etc/polkit-1/rules.d/49-dotfiles-charge-limit.rules
    if ! cmp -s "$DOTFILES/quickshell/data/power/charge-limit.py" "$CHARGE_LIMIT"; then
        sudo install -Dm755 -o root -g root "$DOTFILES/quickshell/data/power/charge-limit.py" "$CHARGE_LIMIT"
    fi
    if ! sudo cmp -s "$DOTFILES/polkit/49-dotfiles-charge-limit.rules" "$rule"; then
        sudo install -Dm644 "$DOTFILES/polkit/49-dotfiles-charge-limit.rules" "$rule"
    fi
    # Pregunta el tope de ahora y lo apunta para la shell. No lo cambia.
    if sudo "$CHARGE_LIMIT" read; then
        ok "tope de carga (Ajustes › Batería › Salud de la batería › Carga optimizada)"
    else
        warn "el chip no contestó: Carga optimizada no saldrá en Ajustes"
    fi
}

# ── Suspensión en las MacBook ─────────────────────────────────────────
#
# Recién instalado Arch, esta Mac se cuelga al suspender. Hacen falta dos cosas
# (cada archivo de systemd/mac-sleep explica la suya):
#   - una regla de udev: que el disco no se quede sin corriente, o no despierta;
#   - un gancho de systemd-sleep: que el sensor de la tapa no la despierte sola
#     cuando duerme con la tapa abierta.
#
# Para quitarlo:
#   sudo rm /etc/udev/rules.d/60-dotfiles-nvme-d3cold.rules \
#           /usr/lib/systemd/system-sleep/dotfiles-lid-wake
MAC_SLEEP_RULE=/etc/udev/rules.d/60-dotfiles-nvme-d3cold.rules
MAC_SLEEP_HOOK=/usr/lib/systemd/system-sleep/dotfiles-lid-wake

mac_sleep_installed() {
    cmp -s "$DOTFILES/systemd/mac-sleep/60-dotfiles-nvme-d3cold.rules" "$MAC_SLEEP_RULE" \
        && cmp -s "$DOTFILES/systemd/mac-sleep/dotfiles-lid-wake" "$MAC_SLEEP_HOOK"
}

install_mac_sleep() {
    local disk
    if ! mac_sleep_installed; then
        sudo install -Dm644 "$DOTFILES/systemd/mac-sleep/60-dotfiles-nvme-d3cold.rules" "$MAC_SLEEP_RULE"
        sudo install -Dm755 "$DOTFILES/systemd/mac-sleep/dotfiles-lid-wake" "$MAC_SLEEP_HOOK"
        sudo udevadm control --reload
    fi
    # La regla vale al arrancar; para que valga ya, se pone a mano.
    for disk in /sys/bus/pci/devices/*; do
        [[ "$(cat "$disk/vendor" 2>/dev/null)" == 0x106b && "$(cat "$disk/device" 2>/dev/null)" == 0x2003 ]] || continue
        [[ "$(cat "$disk/d3cold_allowed")" == 0 ]] || echo 0 | sudo tee "$disk/d3cold_allowed" >/dev/null
    done
    if mac_sleep_installed; then
        ok "suspensión de la MacBook (despierta, y no se despierta sola)"
    else
        warn "no se pudo instalar la suspensión de la MacBook: no suspendas, se quedaría colgada"
    fi
}

enable_services() {
    say "Servicios"

    # Las carpetas de usuario (Imágenes, Descargas…) en el idioma del sistema.
    command -v xdg-user-dirs-update >/dev/null && xdg-user-dirs-update && ok "carpetas de usuario"

    # Los fondos de pantalla de la shell: lo que pongas aquí aparece solo en
    # el selector (menú del sistema › Fondo de pantalla…). La shell también
    # la crea al arrancar; aquí es para que ya exista al copiar tus fondos.
    mkdir -p "$HOME/Pictures/Wallpapers" && ok "~/Pictures/Wallpapers"

    local unit
    # plocate-updatedb.timer: regenera una vez al día el índice de archivos
    # que usa Spotlight. Sin él, plocate busca en una base que nunca cambia.
    for unit in NetworkManager.service bluetooth.service plocate-updatedb.timer; do
        if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
            ok "$unit"
        else
            sudo systemctl enable --now "$unit" && ok "$unit habilitado"
        fi
    done

    # El modo de bajo consumo de Ajustes › Batería. Solo si está instalado:
    # con TLP o auto-cpufreq no se instala (ver PACKAGES).
    if systemctl list-unit-files power-profiles-daemon.service >/dev/null 2>&1 \
            && pacman -Q power-profiles-daemon >/dev/null 2>&1; then
        if systemctl is-enabled --quiet power-profiles-daemon.service 2>/dev/null; then
            ok "power-profiles-daemon.service"
        else
            sudo systemctl enable --now power-profiles-daemon.service && ok "power-profiles-daemon.service habilitado"
        fi
    fi

    # Ajustes › Fecha y hora: la zona horaria automática la cambia sin
    # pedirte contraseña (solo la zona; la hora sí la pide).
    local rule=/etc/polkit-1/rules.d/49-dotfiles-timezone.rules
    # (rules.d es solo de root: hasta para compararla hace falta sudo.)
    if sudo cmp -s "$DOTFILES/polkit/49-dotfiles-timezone.rules" "$rule"; then
        ok "regla de polkit: zona horaria"
    else
        sudo install -Dm644 "$DOTFILES/polkit/49-dotfiles-timezone.rules" "$rule" \
            && ok "regla de polkit: zona horaria sin contraseña"
    fi

    if limit_machine; then
        install_charge_limit
        install_mac_sleep
    fi

    # El timer corre una vez al día: la primera vez no hay índice todavía y
    # Spotlight no encontraría nada hasta mañana. Se arma ya (tarda unos
    # segundos; recorre el disco una sola vez).
    if command -v updatedb >/dev/null && ! plocate_ready; then
        sudo updatedb && ok "índice de plocate creado"
    fi

    # PipeWire viene habilitado de serie en Arch (presets de usuario).
    for unit in pipewire.socket pipewire-pulse.socket wireplumber.service; do
        if systemctl --user is-enabled --quiet "$unit" 2>/dev/null; then
            ok "$unit (usuario)"
        else
            systemctl --user enable --now "$unit" && ok "$unit (usuario) habilitado"
        fi
    done
}

# ¿Hyprland (el que está abierto) tiene cargado hyprglass?
hyprglass_loaded() {
    hyprctl plugin list 2>/dev/null | grep -qi hyprglass
}

# ¿hyprpm ya conoce el plugin (aunque no esté cargado)?
hyprglass_added() {
    hyprpm list 2>/dev/null | grep -qi hyprglass
}

# ── Liquid Glass encendido o apagado ──────────────────────────────────
#
# El interruptor vive en hypr/hosts/glass.lua (no va a git): lo lee Hyprland
# (hosts/init.lua), lo lee y lo escribe la shell (Ajustes › Apariencia ›
# Liquid Glass; data/hyprland/HyprglassRepository.qml) y aquí se crea la
# primera vez. Sin el archivo, encendido.
GLASS_SWITCH="$DOTFILES/hypr/hosts/glass.lua"

# El mismo texto que escribe la shell (HyprglassRepository.switchText).
write_glass_switch() {
    cat > "$GLASS_SWITCH" <<EOF
-- hypr/hosts/glass.lua
--
-- Liquid Glass encendido o apagado. Lo escribe tu shell (Ajustes ›
-- Apariencia › Liquid Glass) y, la primera vez, ./install.sh: apagado en
-- equipos modestos. No lo edites a mano; para volver a lo de fábrica
-- (encendido), bórralo.

local liquid_glass = $1

if hl.plugin and hl.plugin.hyprglass then
    hl.plugin.hyprglass.config({ layers = { enabled = liquid_glass } })
end
EOF
}

glass_switched_off() {
    [[ -f "$GLASS_SWITCH" ]] && grep -Eq '^local liquid_glass *= *false' "$GLASS_SWITCH"
}

# ¿Es un equipo modesto para el vidrio en vivo? El vidrio se desenfoca en la
# gráfica cada vez que algo se mueve; en una integrada de bajo consumo (una
# MacBook 12", una Celeron) eso se lleva la mitad de cada fotograma. La regla:
#   - sin gráfica dedicada: ninguna NVIDIA y una sola gráfica en el equipo, y
#   - procesador de bajo consumo: 4 hilos o menos, o de las series sin
#     ventilador o de entrada (Core m / Y, Celeron, Pentium, Atom, N).
# Se lee de /sys y /proc: no instala ni prueba nada.
modest_machine() {
    local vendor count=0 card
    for card in /sys/class/drm/card[0-9]*/device/vendor; do
        [[ -r "$card" ]] || continue
        vendor=$(<"$card")
        [[ "$vendor" == 0x10de ]] && return 1        # NVIDIA: dedicada
        count=$((count + 1))
    done
    (( count > 1 )) && return 1                      # integrada + dedicada

    local threads model
    threads=$(nproc --all 2>/dev/null || echo 0)
    (( threads > 0 && threads <= 4 )) && return 0
    model=$(grep -m1 '^model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2- || true)
    grep -Eqi -- "$MODEST_CPU" <<<"$model"
}
MODEST_CPU='-[0-9]+Y[0-9]*([[:space:]]|$)|[[:space:]]m[357]-|Celeron|Pentium|Atom|[[:space:]]N[0-9]{2,4}([[:space:]]|$)'

# Decide el vidrio: en un equipo modesto, apagado y sin compilar el plugin (la
# primera vez; después manda lo que elijas en Ajustes). Con --glass, encendido
# pase lo que pase.
setup_glass() {
    local force=$1

    if $force; then
        if glass_switched_off || [[ ! -f "$GLASS_SWITCH" ]]; then
            write_glass_switch true
            ok "Liquid Glass encendido (--glass)"
        fi
        install_hyprglass
        return
    fi

    if [[ ! -f "$GLASS_SWITCH" ]] && modest_machine; then
        write_glass_switch false
        say "Liquid Glass"
        ok "equipo modesto (gráfica integrada de bajo consumo): apagado, paneles en negro"
        ok "  para encenderlo: Ajustes › Apariencia › Liquid Glass, o ./install.sh --glass"
        return
    fi

    if glass_switched_off; then
        say "Liquid Glass"
        ok "apagado (Ajustes › Apariencia): no se compila hyprglass. Para encenderlo: ./install.sh --glass"
        return
    fi

    install_hyprglass
}

# Instala, compila y carga hyprglass. Es por usuario y contra la versión de
# Hyprland que está ABIERTA (hyprpm update le pregunta a ella), así que solo
# se puede desde dentro de Hyprland. hyprpm pide sudo él solo cuando lo
# necesita. Tras actualizar Hyprland con pacman hay que recompilar
# (hyprpm update): la revisión de abajo avisa.
install_hyprglass() {
    say "Liquid glass en vivo (hyprglass)"

    if ! command -v hyprpm >/dev/null; then
        warn "no está hyprpm (va en los paquetes de arriba): sin vidrio en vivo"
        return
    fi
    if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        warn "esto se hace desde Hyprland: entra a tu sesión y corre ./install.sh otra vez"
        return
    fi
    if hyprglass_loaded; then
        ok "cargado"
        return
    fi

    # Los headers de TU Hyprland. Sin esto el plugin no compila (y es lo que
    # hay que repetir cada vez que pacman actualiza Hyprland).
    hyprpm update || { warn "hyprpm update falló: revisa el error de arriba"; return; }

    if ! hyprglass_added; then
        if ! hyprpm add "$HYPRGLASS_URL"; then
            warn "no compiló con su rama principal; probando $HYPRGLASS_FALLBACK"
            hyprpm add "$HYPRGLASS_URL" "$HYPRGLASS_FALLBACK" \
                || { warn "hyprglass no compiló: revisa el error de arriba"; return; }
        fi
    fi

    hyprpm enable hyprglass || true
    if hyprpm reload -n && hyprctl reload >/dev/null; then
        ok "hyprglass cargado: el vidrio de la shell ya va en vivo"
    else
        warn "hyprglass no cargó: hyprpm reload -n te dice por qué"
    fi
}

# El vigilante del portapapeles (hyprland.lua lo arranca al entrar). Aquí
# también, para que uno nuevo entre sin cerrar sesión: watch.sh cambia el
# viejo por el bueno y no hace nada si el bueno ya corría.
CLIPBOARD_WATCH="$CONFIG/quickshell/data/clipboard/watch.sh"

start_clipboard_watcher() {
    say "Portapapeles"
    [[ -n "${WAYLAND_DISPLAY:-}" ]] || { ok "fuera de la sesión gráfica: lo arranca Hyprland al entrar"; return; }
    local said
    if said="$(sh "$CLIPBOARD_WATCH" 2>&1)"; then ok "$said"; else warn "$said"; fi
}

install_blueferry() {
    say "BlueFerry (iPhone)"

    # Instalado por otro camino (no es el paquete blueferry-backend que arma
    # su build.sh): ese no se toca.
    if command -v blueferry >/dev/null && ! pacman -Q blueferry-backend >/dev/null 2>&1; then
        ok "instalado por fuera de este script: no se toca"
        return
    fi

    command -v git >/dev/null || pacman_install git
    if [[ -d "$BLUEFERRY_SRC/.git" ]]; then
        git -C "$BLUEFERRY_SRC" pull --ff-only
    else
        mkdir -p "$(dirname "$BLUEFERRY_SRC")"
        git clone https://github.com/erikwb/blueferry.git "$BLUEFERRY_SRC"
    fi

    # Se compila si el código cambió desde la última instalación hecha desde
    # aquí. Sin esa marca (lo instalaste antes de que existiera) también: así
    # un BlueFerry viejo se pone al día.
    local head have
    head="$(git -C "$BLUEFERRY_SRC" rev-parse HEAD)"
    have="$(pacman -Q blueferry-backend 2>/dev/null | cut -d' ' -f2 || true)"
    if [[ -n "$have" ]] && command -v blueferry-quickshell >/dev/null \
            && [[ "$(cat "$BLUEFERRY_BUILT" 2>/dev/null)" == "$head" ]]; then
        ok "al día ($have, ${head:0:7})"
        return
    fi
    [[ -n "$have" ]] && say "actualizando BlueFerry $have al código de ${head:0:7}"

    # Las herramientas de compilación, y el sistema al día: makepkg instala
    # las dependencias de BlueFerry con pacman.
    local missing
    mapfile -t missing < <(missing_packages "${BLUEFERRY_BUILD[@]}")
    if (( ${#missing[@]} )) || ! $SYNCED; then
        pacman_install "${missing[@]}"
    fi

    # build.sh arma los cuatro paquetes de Arch (backend, gtk, qt, quickshell)
    # y los instala con pacman. El backend trae el servicio de usuario (arranca
    # solo al iniciar sesión) y el drop-in de bluetooth.service (-E -P hfp);
    # al instalarse reinicia Bluetooth para que lo tome.
    (cd "$BLUEFERRY_SRC" && ./build.sh -si)
    printf '%s\n' "$head" > "$BLUEFERRY_BUILT"

    ok "BlueFerry instalado. Empareja el iPhone desde su app: blueferry-quickshell"
}

install_airpods() {
    say "LibrePods (AirPods)"
    local helper
    helper="$(aur_helper)"

    # `librepods` a secas: cualquier versión que lo provea cuenta.
    if [[ -z "$(missing_packages librepods)" ]] || command -v librepods >/dev/null; then
        ok "ya instalado"
    elif [[ -z "$helper" ]]; then
        warn "LibrePods está en el AUR ($AIRPODS_AUR) y no hay paru ni yay: instálalo a mano."
    else
        "$helper" -S --needed "$AIRPODS_AUR"
        ok "LibrePods instalado. Reinicia la shell (pkill qs; qs -d): ella lo arranca."
    fi

    apple_mode
}

install_taildrop() {
    say "Taildrop (Tailscale)"

    local missing
    mapfile -t missing < <(missing_packages "${TAILDROP_PACKAGES[@]}")
    if (( ${#missing[@]} )); then
        pacman_install "${missing[@]}"
    else
        ok "tailscale y python-nautilus"
    fi

    # El servicio de usuario se deja listo pase lo que pase: si tailscaled
    # todavía no anda (falta reiniciar, falta iniciar sesión), `file get
    # --loop` reintenta solo y empieza a recibir en cuanto pueda.
    taildrop_user_service

    # Habilitado no es lo mismo que corriendo: `enable --now` puede salir
    # bien y el demonio caerse un segundo después. Se arranca si hace falta
    # y se ESPERA a que abra su socket antes de pedirle nada.
    if ! systemctl is-enabled --quiet tailscaled.service 2>/dev/null; then
        sudo systemctl enable --now tailscaled.service || true
    elif ! systemctl is-active --quiet tailscaled.service; then
        sudo systemctl restart tailscaled.service || true
    elif tailscale_stale; then
        # Tras actualizar Tailscale, el demonio sigue con el binario viejo
        # hasta que se reinicia.
        sudo systemctl restart tailscaled.service || true
        ok "tailscaled reiniciado: tenía la versión vieja"
    fi

    if tailscale_daemon_up; then
        ok "tailscaled corriendo"
    else
        tailscale_daemon_why
        return 0
    fi

    # Sin esto, recibir y mandar piden sudo, y el servicio de usuario no puede.
    if [[ "$(tailscale_operator)" == "$USER" ]]; then
        ok "operador de Tailscale: $USER"
    elif sudo tailscale set --operator="$USER"; then
        ok "operador de Tailscale: $USER (Taildrop sin sudo)"
    else
        warn "no se pudo poner el operador; a mano: sudo tailscale set --operator=$USER"
    fi

    tailscale_settle
    local state
    state="$(tailscale_state)"

    # Equipo nuevo: se entra a la tailnet aquí mismo. `tailscale up` imprime
    # un enlace, lo abres en el navegador y espera hasta que inicies sesión.
    # Solo si hay alguien en la terminal para hacerlo.
    if [[ "$state" == NeedsLogin && -t 0 ]]; then
        ok "Abre el enlace que sigue para meter este equipo a tu tailnet (Ctrl+C para salir y hacerlo después con: tailscale up):"
        if tailscale up; then
            tailscale_settle
            state="$(tailscale_state)"
        fi
    fi

    local problem
    problem="$(tailscale_state_problem "$state")"
    if [[ -z "$problem" ]]; then
        ok "conectado a tu tailnet"
    else
        warn "$problem"
    fi

    ok "Para que salga en el clic derecho, cierra Nautilus del todo: nautilus -q"
}

taildrop_user_service() {
    systemctl --user daemon-reload
    if systemctl --user is-enabled --quiet taildrop.service 2>/dev/null; then
        systemctl --user restart taildrop.service && ok "taildrop.service (reiniciado)"
    else
        systemctl --user enable --now taildrop.service && ok "taildrop.service habilitado: recibes en Descargas"
    fi
}

# ── Google Drive ──────────────────────────────────────────────────────

# Antes era un solo gdrive.service; ahora hay uno por cuenta (gdrive@.service).
# Se apaga y se quita el viejo: los dos montarían la misma cuenta.
gdrive_migrate() {
    local old="$CONFIG/systemd/user/gdrive.service"
    [[ -L "$old" ]] || return 0
    systemctl --user disable --now gdrive.service 2>/dev/null || true
    rm -f -- "$old"
    ok "gdrive.service (el de una sola cuenta) retirado"
}

# Dónde guarda rclone su configuración (ahí vive el token de Google).
gdrive_conf() {
    rclone config file 2>/dev/null | tail -n1
}

# ¿Está cifrado rclone.conf? (rclone config encryption set)
gdrive_conf_encrypted() {
    local conf
    conf="$(gdrive_conf)"
    [[ -f "$conf" && "$(head -n1 "$conf")" == "# Encrypted rclone configuration File" ]]
}

# ¿Ya conectaste tu cuenta? Se mira el archivo en vez de preguntarle a rclone
# (`rclone listremotes`): si está cifrado, rclone pediría la contraseña, y
# --check no debe preguntar nada. Cifrado = alguien ya lo configuró.
#
# No basta con que exista "[gdrive]": rclone lo escribe ANTES de abrir el
# navegador, así que si cancelas el inicio de sesión queda ahí sin token.
gdrive_has_remote() {
    local conf
    conf="$(gdrive_conf)"
    [[ -f "$conf" ]] || return 1
    gdrive_conf_encrypted && return 0
    gdrive_conf_has token
}

# ¿Tiene valor la opción $1 en la sección [gdrive]? Solo contesta sí o no: el
# valor (el token, el secreto) no se imprime nunca.
gdrive_conf_has() {
    awk -v section="[$GDRIVE_REMOTE]" -v key="$1" '
        /^\[/ { inside = ($0 == section); next }
        inside && $1 == key && $2 == "=" && NF > 2 { found = 1 }
        END { exit !found }
    ' "$(gdrive_conf)"
}

# Los pasos para conseguir el client_id. Los mismos, con enlaces y botones de
# copiar, están en la guía: la abre también el «?» de Ajustes.
gdrive_steps() {
    say "Google pide registrar tu propia app para entrar a tu Drive (gratis, una vez):"
    printf '     1. Crea un proyecto             https://console.cloud.google.com/projectcreate\n'
    printf '     2. Activa Google Drive API      https://console.cloud.google.com/apis/library/drive.googleapis.com\n'
    printf '     3. Pantalla de permiso: Externo https://console.cloud.google.com/auth/overview\n'
    printf '     4. Agrega los permisos          https://console.cloud.google.com/auth/scopes\n'
    printf '     5. Política de privacidad       https://console.cloud.google.com/auth/branding\n'
    printf '     6. Publica la app               https://console.cloud.google.com/auth/audience\n'
    printf '     7. Cliente «App de escritorio»  https://console.cloud.google.com/auth/clients\n'
    say "La guía completa: $GDRIVE_GUIDE"
}

# Conecta la primera cuenta. Lo hace el mismo script que usa Ajustes: valida el
# ID, abre el navegador, monta la carpeta y la pone en la barra de Archivos.
gdrive_connect() {
    local id="" secret="" answer

    gdrive_steps
    if ask "¿Abrir la guía en el navegador?"; then
        xdg-open "$GDRIVE_GUIDE" >/dev/null 2>&1 &
    fi
    read -rp "    ID de cliente (vacío = después): " id
    [[ -n "$id" ]] || return 1
    # -s: no se ve al escribirlo ni queda en la terminal.
    read -rsp "    Secreto (no se ve al pegarlo): " secret
    echo

    answer="$(printf '%s\n%s\n' "$id" "$secret" | bash "$GDRIVE_ACCOUNTS" add "$GDRIVE_REMOTE")"
    [[ "$answer" == ok ]] && return 0
    case "$answer" in
        *client) warn "eso no parece un ID de cliente: termina en .apps.googleusercontent.com" ;;
        *secret) warn "falta el secreto" ;;
        *mount)  warn "la cuenta quedó conectada, pero no se montó: journalctl --user -u $GDRIVE_UNIT -n 30"; return 0 ;;
        *)       warn "no se terminó de iniciar sesión en Google" ;;
    esac
    return 1
}

# Que salga en la barra lateral de Nautilus, junto a Documentos y Descargas.
# GTK lee sus marcadores de este archivo: una línea "file://ruta Nombre".
gdrive_bookmark() {
    local file="$CONFIG/gtk-3.0/bookmarks" line="file://$GDRIVE_MOUNT Google Drive"
    mkdir -p "$(dirname "$file")"
    if grep -qF "file://$GDRIVE_MOUNT" "$file" 2>/dev/null; then
        ok "Google Drive ya está en la barra lateral de Archivos"
    else
        printf '%s\n' "$line" >> "$file"
        ok "Google Drive agregado a la barra lateral de Archivos"
    fi
}

# Opcional: cifrar rclone.conf, para que quien se lleve el disco no se lleve
# también la llave de tu Drive. Vale la pena en una laptop o en un disco sin
# LUKS. Los archivos que ya abriste siguen sin cifrar en ~/.cache/rclone.
#
# La contraseña es al azar, distinta en cada equipo, y va directo al llavero:
# nunca se imprime ni pasa como argumento (los argumentos se ven con `ps`). No
# hay que recordarla. Si se pierde, se conecta la cuenta otra vez y ya.
gdrive_encrypt() {
    local lookup="secret-tool lookup service rclone-config" was_active=false done=false

    # Si ya había una guardada se usa esa: podría ser tuya, no se pisa.
    if ! $lookup >/dev/null 2>&1; then
        head -c 32 /dev/urandom | base64 -w0 \
            | secret-tool store --label="rclone (Google Drive)" service rclone-config 2>/dev/null
        # Se comprueba ANTES de cifrar: sin contraseña guardada, el archivo
        # quedaría cerrado para siempre.
        if ! $lookup >/dev/null 2>&1; then
            warn "el llavero no guardó la contraseña: rclone.conf se queda sin cifrar"
            return 1
        fi
    fi

    # El rclone que ya está montado recuerda la configuración sin contraseña, y
    # al renovar el token podría reescribirla sin cifrar. Se para antes.
    if systemctl --user is-active --quiet "$GDRIVE_UNIT"; then
        was_active=true
        systemctl --user stop "$GDRIVE_UNIT"
    fi

    if RCLONE_PASSWORD_COMMAND="$lookup" rclone config encryption set >/dev/null </dev/null \
        && gdrive_conf_encrypted; then
        ok "rclone.conf cifrado; su contraseña está en tu llavero"
        done=true
    else
        warn "no se pudo cifrar rclone.conf: se queda como estaba"
    fi

    if $was_active; then
        systemctl --user start "$GDRIVE_UNIT" || warn "$GDRIVE_UNIT no volvió a montar: journalctl --user -u $GDRIVE_UNIT -n 30"
    fi
    $done
}

install_gdrive() {
    say "Google Drive (rclone)"

    local missing
    mapfile -t missing < <(missing_packages "${GDRIVE_PACKAGES[@]}")
    if (( ${#missing[@]} )); then
        pacman_install "${missing[@]}"
    else
        ok "rclone, fuse3 y el llavero"
    fi

    # Conectar la cuenta: rclone abre el navegador, inicias sesión EN GOOGLE y
    # Google le entrega un token a rclone. Tu contraseña no pasa por aquí.
    if gdrive_has_remote; then
        ok "cuenta de Google conectada (remoto «$GDRIVE_REMOTE»)"
    elif [[ -t 0 ]] && ask "¿Conectar tu cuenta de Google ahora? Se abre el navegador"; then
        if gdrive_connect; then
            ok "cuenta conectada: el token quedó en $(gdrive_conf)"
        else
            warn "tu cuenta no quedó conectada. Cuando quieras: Ajustes › Cuentas de internet › Añadir cuenta…"
            return 0
        fi
    else
        ok "listo para después: Ajustes › Cuentas de internet › Añadir cuenta… (el «?» trae los pasos)"
        return 0
    fi

    # El token es la llave de tu Drive: que solo tú puedas leerlo.
    chmod 600 "$(gdrive_conf)" 2>/dev/null || true

    if gdrive_conf_encrypted; then
        ok "rclone.conf está cifrado"
    elif ask "¿Cifrar el token de Google? Útil en laptops (si Drive está montado, se vuelve a montar)"; then
        gdrive_encrypt || true
    fi

    gdrive_bookmark

    systemctl --user daemon-reload
    if systemctl --user is-active --quiet "$GDRIVE_UNIT"; then
        ok "$GDRIVE_UNIT ya está montado en $GDRIVE_MOUNT"
    elif systemctl --user enable --now "$GDRIVE_UNIT"; then
        ok "$GDRIVE_UNIT habilitado: tu Drive está en $GDRIVE_MOUNT"
    else
        warn "$GDRIVE_UNIT no arrancó: journalctl --user -u $GDRIVE_UNIT -n 30"
    fi
}

# ¿Ya está el DeviceID de Apple, activo (sin comentar)?
apple_mode_on() {
    grep -qiE '^[[:space:]]*DeviceID[[:space:]]*=[[:space:]]*bluetooth:004c:' "$BT_CONF" 2>/dev/null
}

# Reescribe main.conf: quita cualquier DeviceID activo (y la marca de aquí) y,
# con "on", pone el de Apple justo debajo de [General]. Lo demás queda igual.
# Antes guarda una copia en tu carpeta de respaldo.
write_apple_mode() {
    local mode="$1" tmp
    tmp="$(mktemp)"

    if [[ -f "$BT_CONF" ]]; then
        mkdir -p "$BACKUP"
        cp "$BT_CONF" "$BACKUP/bluetooth-main.conf"
        ok "copia de $BT_CONF en $BACKUP/bluetooth-main.conf"
    fi

    awk -v mode="$mode" -v mark="$APPLE_MARK" -v line="DeviceID = $APPLE_DEVICE_ID" '
        /^[[:space:]]*DeviceID[[:space:]]*=/ { next }
        index($0, "# dotfiles: modo Apple") == 1 { next }
        { print }
        mode == "on" && !done && /^[[:space:]]*\[General\][[:space:]]*$/ {
            print mark; print line; done = 1
        }
        END {
            if (mode == "on" && !done) { print "[General]"; print mark; print line }
        }
    ' "$( [[ -f "$BT_CONF" ]] && echo "$BT_CONF" || echo /dev/null )" > "$tmp"

    sudo install -Dm644 "$tmp" "$BT_CONF"
    rm -f "$tmp"

    # Sin reiniciar, bluetoothd sigue con la identidad vieja.
    sudo systemctl restart bluetooth
}

apple_mode() {
    say "Modo Apple (funciones completas de los AirPods)"

    if apple_mode_on; then
        ok "activado: tu PC se presenta como un aparato de Apple"
        if ask "¿Quitarlo y volver a la identidad normal? (reinicia Bluetooth)"; then
            write_apple_mode off
            ok "quitado. Vuelve a conectar tus AirPods para que lo noten."
        fi
        return
    fi

    cat <<EOF
   Los AirPods guardan algunas funciones para los aparatos de Apple. Para
   tenerlas, tu PC puede presentarse como uno: se agrega a $BT_CONF
       DeviceID = $APPLE_DEVICE_ID
   Tu MAC no cambia. LibrePods lo marca "bajo tu propio riesgo": la PC se
   presenta así ante TODOS tus aparatos Bluetooth, también el iPhone.
   Se reinicia Bluetooth: lo conectado se desconecta unos segundos.
   Se quita igual: vuelve a correr ./install.sh --airpods.
EOF

    if ask "¿Presentar tu PC como un aparato de Apple?"; then
        write_apple_mode on
        ok "activado. Si tus AirPods no lo notan, olvídalos en Ajustes › Bluetooth y vuelve a emparejarlos."
    else
        ok "se queda con la identidad normal"
    fi
}

# Las llamadas normales del iPhone (app Teléfono) solo se contestan desde la
# isla por aquí: el iPhone no les pone botones. Se le pregunta a BlueFerry
# (su servicio tiene que estar corriendo) y se dice qué hacer en cada estado.
check_calls() {
    local state
    state="$(timeout 5 blueferry calls 2>/dev/null | sed -n 's/^Calls: \([a-z_]*\).*/\1/p' || true)"

    case "$state" in
        ready)
            ok "llamadas del iPhone en la PC: listas (se contestan desde la isla)" ;;
        disabled)
            ok "llamadas del iPhone en la PC: apagadas (para contestar las normales desde la isla: ./install.sh --calls)" ;;
        unavailable)
            warn "llamadas del iPhone: oFono no corre o no te deja usarlo (./install.sh --calls)" ;;
        searching)
            warn "llamadas del iPhone: oFono no encuentra el iPhone. Con el iPhone conectado:"
            warn "  sudo systemctl restart ofono   (después de WirePlumber; ver blueferry/install.sh --status)" ;;
        connecting)
            ok "llamadas del iPhone en la PC: conectando con el iPhone" ;;
        bluez_conflict)
            warn "llamadas del iPhone: bluetoothd se queda el canal (./install.sh --blueferry --calls)" ;;
        "")
            ok "llamadas del iPhone: sin datos (¿BlueFerry está corriendo y el iPhone conectado?)" ;;
        *)
            ok "llamadas del iPhone: $state" ;;
    esac
}

# ¿Falta el vidrio en vivo? Solo si lo quieres (Liquid Glass encendido, y no es
# un equipo modesto que aún no ha elegido) y Hyprland contesta que no lo tiene:
# nunca se instaló, o pacman actualizó Hyprland y hay que recompilarlo.
# Sin hyprpm no se dice: ya sale él como paquete. No se usa `hyprpm list`, que
# la primera vez pide sudo.
hyprglass_missing() {
    glass_switched_off && return 1
    [[ ! -f "$GLASS_SWITCH" ]] && modest_machine && return 1
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || return 1
    command -v hyprpm >/dev/null || return 1

    local plugins
    plugins="$(hyprctl plugin list 2>/dev/null)" || return 1
    [[ -n "$plugins" ]] && ! grep -qi hyprglass <<<"$plugins"
}

# Lo que falta de PACKAGES y AUR_PACKAGES, y los plugins de Hyprland, uno por
# línea y sin colores: "repo nombre", "aur nombre" o "plugin nombre". Es para otro programa (update.sh y, a
# través de él, Ajustes › Actualización de software), no para leerlo tú.
print_missing() {
    local package
    for package in $(missing_packages "${PACKAGES[@]}"); do
        echo "repo $package"
    done
    for package in $(missing_packages "${AUR_PACKAGES[@]}"); do
        echo "aur $package"
    done
    if hyprglass_missing; then
        echo "plugin hyprglass"
    fi
}

check() {
    say "Revisión"
    local problems=0

    local missing
    mapfile -t missing < <(missing_packages "${PACKAGES[@]}")
    if (( ${#missing[@]} )); then
        warn "paquetes que faltan: ${missing[*]}"; problems=$((problems + 1))
    else
        ok "paquetes de los repos"
    fi

    mapfile -t missing < <(missing_packages "${AUR_PACKAGES[@]}")
    if (( ${#missing[@]} )); then
        warn "paquetes del AUR que faltan: ${missing[*]}"; problems=$((problems + 1))
    else
        ok "paquetes del AUR"
    fi

    local version
    version="$(Hyprland --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    if [[ -n "$version" ]] && version_ge "$version" "$MIN_HYPRLAND"; then
        ok "Hyprland $version"
    else
        warn "Hyprland ${version:-no encontrado}: la config Lua necesita $MIN_HYPRLAND o más"
        problems=$((problems + 1))
    fi

    # qs escribe su versión por stderr.
    version="$(qs --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    if [[ -n "$version" ]] && version_ge "$version" "$MIN_QUICKSHELL"; then
        ok "Quickshell $version"
    else
        warn "Quickshell ${version:-no encontrado}: la shell necesita $MIN_QUICKSHELL o más"
        problems=$((problems + 1))
    fi

    # El vidrio en vivo. Solo se puede preguntar desde Hyprland. Apagado
    # (Ajustes › Apariencia, o un equipo modesto) no hace falta el plugin.
    if glass_switched_off; then
        ok "Liquid Glass apagado: paneles en negro (Ajustes › Apariencia, o ./install.sh --glass)"
    elif [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        if hyprglass_loaded; then
            ok "liquid glass en vivo (hyprglass)"
        elif command -v hyprpm >/dev/null && hyprglass_added; then
            # Lo más común: pacman actualizó Hyprland y el plugin quedó
            # compilado para la versión anterior.
            warn "hyprglass está instalado pero no cargó: hyprpm update && hyprpm reload -n"
            problems=$((problems + 1))
        else
            warn "sin hyprglass: el vidrio es una foto que no se mueve (./install.sh)"
            problems=$((problems + 1))
        fi
    fi

    # El vigilante del portapapeles: el bueno (store.sh) y no el de antes.
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        if pgrep -f "wl-paste --watch sh .*/data/clipboard/store.sh" >/dev/null; then
            ok "vigilante del portapapeles (store.sh)"
        elif pgrep -f "wl-paste --watch cliphist store" >/dev/null; then
            warn "el portapapeles usa el vigilante viejo, sin hora ni app: sh $CLIPBOARD_WATCH"
            problems=$((problems + 1))
        else
            warn "el portapapeles no está guardando historial: sh $CLIPBOARD_WATCH"
            problems=$((problems + 1))
        fi
    fi

    local target name
    for target in hypr quickshell pipewire; do
        if [[ "$(readlink -f "$CONFIG/$target" 2>/dev/null)" == "$(readlink -f "$DOTFILES/$target")" ]]; then
            ok "$CONFIG/$target → dotfiles"
        else
            warn "$CONFIG/$target no apunta a $DOTFILES/$target"; problems=$((problems + 1))
        fi
    done

    # WirePlumber va archivo por archivo (la carpeta la comparte BlueFerry).
    local wp_conf wp_dest
    for wp_conf in "$DOTFILES"/wireplumber/wireplumber.conf.d/*.conf; do
        wp_dest="$CONFIG/wireplumber/wireplumber.conf.d/$(basename "$wp_conf")"
        if [[ "$(readlink -f "$wp_dest" 2>/dev/null)" == "$(readlink -f "$wp_conf")" ]]; then
            ok "$wp_dest → dotfiles"
        else
            warn "$wp_dest no apunta a $wp_conf (./install.sh --links)"; problems=$((problems + 1))
        fi
    done

    # `fc-list -q` y no `fc-list | grep -q`: con pipefail, grep cierra el tubo
    # al encontrarla, fc-list muere por SIGPIPE y la revisión decía que no está.
    if fc-list -q SFShellSymbols 2>/dev/null; then
        ok "fuente de íconos (SFShellSymbols)"
    else
        warn "la fuente de íconos SFShellSymbols no está registrada (./install.sh --links)"; problems=$((problems + 1))
    fi

    name="$(cut -d. -f1 /etc/hostname 2>/dev/null | tr -d '[:space:]' || true)"
    if [[ -n "$name" && -f "$DOTFILES/hypr/hosts/$name.lua" ]]; then
        ok "perfil de máquina: hosts/$name.lua"
    else
        warn "sin hosts/${name:-<hostname>}.lua: se usa hosts/default.lua (un monitor, latam)"
        warn "  para personalizarlo: cp hypr/hosts/default.lua hypr/hosts/$name.lua"
    fi

    # El agente de emparejamiento corre con el python3 del sistema: es ese
    # el que tiene que encontrar gi (python-gobject).
    if python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null; then
        ok "python-gobject (emparejar teclados con código)"
    else
        warn "python3 no encuentra python-gobject: no podrás emparejar teclados desde Ajustes"
        problems=$((problems + 1))
    fi

    # El indicador de Bloq Mayús bajo el cursor de texto es un programa en C
    # que la shell compila al arrancar (data/input/caps-caret.sh): aquí solo
    # se revisa que se pueda compilar.
    if command -v cc >/dev/null && command -v wayland-scanner >/dev/null \
        && pkg-config --exists wayland-client cairo pangocairo 2>/dev/null; then
        ok "caps-caret se puede compilar (Bloq Mayús bajo el cursor de texto)"
    else
        warn "no se puede compilar caps-caret (base-devel, wayland, cairo, pango): no habrá indicador de Bloq Mayús"
        problems=$((problems + 1))
    fi

    # Sin hunspell, caps-caret se compila igual pero no corrige.
    if pkg-config --exists hunspell 2>/dev/null \
        && compgen -G "/usr/share/hunspell/es_*.dic" >/dev/null; then
        ok "hunspell y su diccionario de español (autocorrección)"
    else
        warn "falta hunspell o hunspell-es_mx: no habrá autocorrección"
        problems=$((problems + 1))
    fi

    # El impulso al interactuar (quickshell/domain/power/Boost.qml): solo en un
    # equipo con batería y power-profiles-daemon. Su ayudante es un programa en
    # C que la shell compila al arrancar (data/power/boost-hold.sh). Si falta
    # algo no es que el equipo esté mal: es que aquí no hay impulso. Por eso
    # avisa sin sumar a los problemas.
    if compgen -G "/sys/class/power_supply/BAT*" >/dev/null \
        && pacman -Qq power-profiles-daemon >/dev/null 2>&1; then
        if ! systemctl is-active --quiet power-profiles-daemon; then
            warn "power-profiles-daemon no está corriendo: sin impulso al interactuar ni modo de bajo consumo"
        elif command -v cc >/dev/null && pkg-config --exists libsystemd 2>/dev/null; then
            ok "impulso al interactuar: su ayudante se puede compilar (Ajustes › Apariencia)"
        else
            warn "no se puede compilar boost-hold (base-devel, systemd-libs): no habrá impulso al interactuar"
        fi
    fi

    # Los atajos que van directo a la shell: hl.dsp.global("quickshell:<nombre>").
    # El nombre vive en tres sitios (hypr/, el GlobalShortcut de quickshell/modules
    # y la chuleta, binds.py). Si no coinciden, la tecla no hace nada y Hyprland
    # no avisa: se revisa aquí.
    local shortcut lost=""
    for shortcut in $(grep -rhoE 'quickshell:[A-Za-z0-9_.-]+' "$DOTFILES/hypr" --include='*.lua' | sort -u); do
        grep -rqF "name: \"${shortcut#quickshell:}\"" "$DOTFILES/quickshell/modules" --include='*.qml' \
            || lost+=" $shortcut"
        grep -qF "\"$shortcut\"" "$DOTFILES/quickshell/data/hyprland/binds.py" \
            || lost+=" $shortcut(chuleta)"
    done
    if [[ -z "$lost" ]]; then
        ok "atajos directos: los nombres coinciden en Hyprland, la shell y la chuleta"
    else
        warn "atajos directos sin pareja:$lost (ver hypr/theme/config/keybindings.lua)"
        problems=$((problems + 1))
    fi

    if limit_machine; then
        if cmp -s "$DOTFILES/quickshell/data/power/charge-limit.py" "$CHARGE_LIMIT" && [[ -r /var/lib/dotfiles/charge-limit ]]; then
            ok "tope de carga: $(cat /var/lib/dotfiles/charge-limit) %"
        else
            warn "tope de carga sin instalar o viejo: sin Carga optimizada en Ajustes (./install.sh --charge-limit)"
            problems=$((problems + 1))
        fi
    fi

    if limit_machine; then
        if mac_sleep_installed; then
            ok "suspensión de la MacBook"
        else
            warn "suspensión de la MacBook sin instalar: al suspender se queda colgada (./install.sh --mac-sleep)"
            problems=$((problems + 1))
        fi
    fi

    # Code solo lo dice con su accesibilidad encendida (ver code_accessibility).
    local code_dir
    for code_dir in "Code" "Code - OSS" "VSCodium"; do
        [[ -d "$CONFIG/$code_dir" ]] || continue
        if grep -qE '"editor\.accessibilitySupport"[[:space:]]*:[[:space:]]*"on"' \
                "$CONFIG/$code_dir/User/settings.json" 2>/dev/null; then
            ok "$code_dir: accesibilidad encendida (Bloq Mayús bajo el cursor)"
        else
            warn "$code_dir: sin \"editor.accessibilitySupport\": \"on\" no sale Bloq Mayús en Code (./install.sh --links)"
            problems=$((problems + 1))
        fi
    done

    # Y para Code y los popovers de GTK, el cursor de texto se pregunta por
    # accesibilidad (data/input/caps-focus.py).
    if python3 -c 'import gi; gi.require_version("Atspi", "2.0")' 2>/dev/null; then
        ok "AT-SPI (Bloq Mayús bajo el cursor de texto en Code y en los popovers de GTK)"
    else
        warn "python3 no encuentra Atspi (at-spi2-core): en Code y en los popovers de GTK no saldrá Bloq Mayús"
        problems=$((problems + 1))
    fi

    if plocate_ready; then
        ok "índice de plocate (Spotlight › Archivos)"
    else
        warn "sin índice de plocate: Spotlight no encuentra archivos (sudo updatedb)"
        problems=$((problems + 1))
    fi

    if command -v blueferry >/dev/null; then
        ok "BlueFerry $(pacman -Q blueferry-backend 2>/dev/null | cut -d' ' -f2 || true)"
        command -v blueferry-quickshell-bridge >/dev/null \
            || warn "falta blueferry-quickshell-bridge: no podrás responder desde la isla"
        # Los BlueFerry viejos arrancan bluetoothd solo con -E, sin -P hfp, y
        # con eso las llamadas no llegan (blueferry/install.sh se detiene).
        if [[ -f "$BLUEFERRY_DROPIN" ]] && ! grep -q -- '-P hfp' "$BLUEFERRY_DROPIN"; then
            warn "tu BlueFerry es de antes de -P hfp: actualízalo (./install.sh --blueferry)"
            problems=$((problems + 1))
        fi
        check_calls
    else
        warn "BlueFerry no está: sin notificaciones del iPhone (./install.sh --blueferry)"
    fi

    if command -v librepods >/dev/null; then
        ok "LibrePods (AirPods)"
        if apple_mode_on; then
            ok "modo Apple activado (funciones completas de los AirPods)"
        else
            ok "modo Apple desactivado (para activarlo: ./install.sh --airpods)"
        fi
    else
        warn "LibrePods no está: tus AirPods suenan, pero sin control de ruido (./install.sh --airpods)"
    fi

    if command -v tailscale >/dev/null; then
        ok "Tailscale $(tailscale version 2>/dev/null | head -n1 || true)"
        if ! systemctl is-active --quiet tailscaled.service 2>/dev/null; then
            if kernel_needs_reboot; then
                warn "tailscaled no corre: se actualizó el kernel y falta reiniciar"
            else
                warn "tailscaled no está corriendo: sudo systemctl enable --now tailscaled"
            fi
            problems=$((problems + 1))
        elif tailscale_stale; then
            warn "tailscaled sigue con la versión vieja: sudo systemctl restart tailscaled"
            problems=$((problems + 1))
        fi
        if [[ "$(tailscale_operator)" != "$USER" ]]; then
            warn "Taildrop necesita: sudo tailscale set --operator=$USER"
            problems=$((problems + 1))
        fi
        local ts_problem=""
        if systemctl is-active --quiet tailscaled.service 2>/dev/null; then
            ts_problem="$(tailscale_state_problem "$(tailscale_state)")"
        fi
        if [[ -n "$ts_problem" ]]; then
            warn "$ts_problem"
            problems=$((problems + 1))
        fi
        if systemctl --user is-enabled --quiet taildrop.service 2>/dev/null; then
            ok "Taildrop recibe en $(xdg-user-dir DOWNLOAD 2>/dev/null || echo "$HOME")"
        else
            warn "taildrop.service no está habilitado: no recibes archivos (./install.sh --taildrop)"
        fi
        if [[ -n "$(missing_packages python-nautilus)" ]]; then
            warn "falta python-nautilus: sin «Enviar con Tailscale» en Nautilus (./install.sh --taildrop)"
        fi
    else
        warn "Tailscale no está: sin Taildrop (./install.sh --taildrop)"
    fi

    say "Google Drive"
    if command -v rclone >/dev/null; then
        if ! gdrive_has_remote; then
            warn "rclone está, pero falta conectar tu cuenta de Google (Ajustes › Cuentas de internet)"
        elif ! systemctl --user is-enabled --quiet "$GDRIVE_UNIT" 2>/dev/null; then
            warn "$GDRIVE_UNIT no está habilitado: tu Drive no se monta solo (./install.sh --gdrive)"
        elif mountpoint -q "$GDRIVE_MOUNT" 2>/dev/null; then
            ok "Google Drive montado en $GDRIVE_MOUNT ($(gdrive_conf_encrypted && echo "token cifrado" || echo "token sin cifrar"))"
        else
            warn "Google Drive no está montado: journalctl --user -u $GDRIVE_UNIT -n 30"
            problems=$((problems + 1))
        fi
        if gdrive_has_remote && ! gdrive_conf_encrypted && ! gdrive_conf_has client_id; then
            warn "Google Drive usa el client_id compartido de rclone, que van a retirar: crea el tuyo (README)"
            problems=$((problems + 1))
        fi
        # El token da acceso a tu Drive: si otros usuarios pueden leerlo, es un problema.
        local gconf
        gconf="$(gdrive_conf)"
        if [[ -f "$gconf" && "$(stat -c %a "$gconf")" != 600 ]]; then
            warn "$gconf lo pueden leer otros usuarios: chmod 600 \"$gconf\""
            problems=$((problems + 1))
        fi
    else
        warn "rclone no está: sin Google Drive como carpeta (./install.sh --gdrive)"
    fi

    if (( problems == 0 )); then
        ok "todo en orden"
    else
        warn "$problems cosa(s) por revisar"
    fi
}

usage() {
    sed -n '3,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}


# ── Principal ─────────────────────────────────────────────────────────

main() {
    local only_links=false only_check=false only_missing=false only_hyprglass=false only_limit=false only_sleep=false with_blueferry=false with_calls=false
    local with_airpods=false with_taildrop=false with_gdrive=false with_glass=false arg
    for arg in "$@"; do
        case "$arg" in
            --links)     only_links=true ;;
            --check)     only_check=true ;;
            --missing)   only_missing=true ;;
            --hyprglass) only_hyprglass=true ;;
            --charge-limit) only_limit=true ;;
            --mac-sleep) only_sleep=true ;;
            --blueferry) with_blueferry=true ;;
            --calls)     with_calls=true ;;
            --airpods)   with_airpods=true ;;
            --taildrop)  with_taildrop=true ;;
            --gdrive)    with_gdrive=true ;;
            --glass)     with_glass=true ;;
            -h|--help)   usage; exit 0 ;;
            *)           usage; die "opción desconocida: $arg" ;;
        esac
    done

    command -v pacman >/dev/null || die "esto es para Arch Linux (no encuentro pacman)"
    [[ $EUID -eq 0 ]] && die "córrelo como tu usuario, no con sudo: pide la contraseña cuando la necesita"

    if $only_check; then
        check
        return
    fi

    if $only_hyprglass; then
        install_hyprglass
        return
    fi

    if $only_limit; then
        limit_machine || die "este equipo no lo necesita o no está probado (ver quickshell/data/power/charge-limit.py)"
        install_charge_limit
        return
    fi

    if $only_sleep; then
        limit_machine || die "este equipo no lo necesita o no está probado (ver systemd/mac-sleep)"
        install_mac_sleep
        return
    fi

    if $only_missing; then
        print_missing
        return
    fi

    if $only_links; then
        install_links
        return
    fi

    install_packages
    install_links
    enable_services
    start_clipboard_watcher
    setup_glass "$with_glass"
    $with_blueferry && install_blueferry
    $with_calls && "$DOTFILES/blueferry/install.sh"
    $with_airpods && install_airpods
    $with_taildrop && install_taildrop
    $with_gdrive && install_gdrive

    echo
    check
    echo
    say "Listo. Si Hyprland ya estaba abierto:"
    say "  hyprctl reload        (atajos, reglas, hosts)"
    say "  pkill qs; qs -d       (la shell)"
    say "  hyprsunset --identity &   (solo la primera vez; luego lo arranca el autostart)"
}

main "$@"
