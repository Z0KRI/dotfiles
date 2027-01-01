#!/usr/bin/env bash
#
# Pone estos dotfiles al día con GitHub, en esta máquina. Es lo mismo que
# Ajustes › General › Actualización de software, y también se corre a mano:
#
#   ./update.sh            busca, te enseña qué cambió y pregunta antes de instalar
#   ./update.sh --yes      igual, sin preguntar
#   ./update.sh --status   solo busca; contesta clave=valor (lo lee la shell)
#   ./update.sh --apply    instala sin preguntar (lo usa Ajustes)
#   ./update.sh --packages instala solo los paquetes que falten (Ajustes › Instalar)
#
# Instalar son cuatro pasos (y uno antes, si lo pides desde Ajustes: tu
# contraseña, por la ventana de la shell. Con ese permiso se instalan ahí mismo
# los paquetes de los repos que el update necesite):
#   1. git merge --ff-only con tu rama de GitHub. "Fast-forward" quiere decir
#      que solo avanza: nunca mezcla ni reescribe. Si tu copia tiene commits
#      que GitHub no tiene, o cambios sin guardar en un archivo que llega
#      nuevo, se detiene y te dice por qué.
#   2. ./install.sh --links: enlaces y fuente nuevos (no usa sudo).
#   3. hyprctl reload, si cambió algo de hypr/. Y el vigilante del
#      portapapeles: si corre uno viejo, se cambia por el de ahora
#      (quickshell/data/clipboard/watch.sh; si ya era el bueno, no hace nada).
#   4. pkill qs; qs -d: la shell nueva, desde cero. Quickshell se recarga
#      sola al ver archivos nuevos, pero a medias (lo que ya estaba vivo se
#      queda vivo) y de ahí salen errores raros. Reiniciarla es lo seguro.
#
# Desde la terminal, los paquetes nuevos NO se instalan (piden sudo), y los del
# AUR nunca: se avisa cuáles faltan y tú corres ./install.sh.
#
# El avance se escribe en ~/.local/state/dotfiles/update (clave=valor). La
# shell lo vigila; como el paso 4 la cierra, la shell nueva lo lee al
# arrancar y así sabe cómo terminó.

set -uo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
STATE_FILE="$STATE_DIR/update"
LOG_FILE="$STATE_DIR/update.log"

# Sin preguntas de usuario y contraseña: si el remoto las pide, mejor que
# falle (y se diga) a que se quede esperando una terminal que no existe.
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes}"
# Los textos de git en inglés: los errores se reconocen por su texto.
export LC_ALL=C

say()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m !\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m ✗\033[0m %s\n' "$*" >&2; }

emit() { printf '%s=%s\n' "$1" "$2"; }

git_() { git -C "$DOTFILES" "$@"; }

# ── Dónde estamos ─────────────────────────────────────────────────────
#
# Llena REPO, BRANCH, UPSTREAM y REMOTE. Si algo impide actualizar, deja en
# ERROR una palabra (la entiende la shell) y en ERROR_TEXT la explicación.
ERROR="" ERROR_TEXT=""
REPO="" BRANCH="" UPSTREAM="" REMOTE=""

locate() {
    if ! REPO="$(git_ rev-parse --show-toplevel 2>/dev/null)"; then
        ERROR="not-a-repo"
        ERROR_TEXT="$DOTFILES no es un repositorio de git: no hay de dónde actualizar."
        return 1
    fi

    if ! BRANCH="$(git_ symbolic-ref --quiet --short HEAD)"; then
        ERROR="detached"
        ERROR_TEXT="Tu copia no está en ninguna rama (HEAD suelto). Cámbiate a main: git switch main"
        return 1
    fi

    if ! UPSTREAM="$(git_ rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
        ERROR="no-upstream"
        ERROR_TEXT="La rama $BRANCH no sigue a ninguna de GitHub. Para que siga a main: git branch -u origin/main"
        return 1
    fi

    REMOTE="$(git_ config "branch.$BRANCH.remote" || echo origin)"
}

# Trae lo nuevo de GitHub. Deja en FETCH_ERROR la última línea de git si
# falla (sin internet, el remoto pide contraseña...).
FETCH_ERROR=""
fetch() {
    local output
    if output="$(timeout 60 git -C "$REPO" fetch --quiet --no-tags "$REMOTE" 2>&1)"; then
        return 0
    fi
    # La primera línea "fatal:" o "error:" es la que dice qué pasó; las de
    # después son consejos genéricos de git.
    FETCH_ERROR="$(printf '%s\n' "$output" | grep -m1 -E '^(fatal|error):' | sed -E 's/^(fatal|error): //')"
    [[ -n "$FETCH_ERROR" ]] || FETCH_ERROR="$(printf '%s\n' "$output" | grep -v '^\s*$' | tail -n1)"
    [[ -n "$FETCH_ERROR" ]] || FETCH_ERROR="git fetch no contestó en 60 segundos"
    return 1
}

# Lo mismo que fetch, contando cuánto lleva: git escribe "Receiving objects:
# 45% (9/20)" en una línea que se reescribe con \r. Va del 10 al 40 de la barra.
fetch_with_progress() {
    local raw code
    raw="$(mktemp)"
    timeout 300 git -C "$REPO" fetch --progress --no-tags "$REMOTE" 2>&1 \
        | while IFS= read -r -d $'\r' line || [[ -n "$line" ]]; do
            printf '%s\n' "$line" >> "$raw"
            if [[ "$line" =~ Receiving\ objects:\ +([0-9]+)% ]]; then
                step fetching $((10 + BASH_REMATCH[1] * 30 / 100))
            fi
        done
    code="${PIPESTATUS[0]}"
    if (( code != 0 )); then
        FETCH_ERROR="$(grep -m1 -E '^(fatal|error):' "$raw" | sed -E 's/^(fatal|error): //')"
        [[ -n "$FETCH_ERROR" ]] || FETCH_ERROR="git fetch no terminó"
    fi
    rm -f -- "$raw"
    return "$code"
}

# Los archivos con cambios sin guardar que el update también cambia: con
# ellos, el merge se negaría a pisarlos.
conflicts() {
    comm -12 \
        <(git_ diff --name-only "$(git_ merge-base HEAD '@{u}')" '@{u}' | sort) \
        <(git_ status --porcelain --untracked-files=no | cut -c4- | sort)
}

# A qué partes de tu escritorio les toca el update, por carpeta.
areas_of() {
    local from="$1" to="$2"
    git_ diff --name-only "$from" "$to" | cut -d/ -f1 | sort -u | while read -r top; do
        case "$top" in
            quickshell)                        echo shell ;;
            hypr)                              echo hyprland ;;
            install.sh|applications|fonts)     echo install ;;
            blueferry)                         echo blueferry ;;
            *)                                 echo other ;;
        esac
    done | sort -u
}

# ── --status ──────────────────────────────────────────────────────────
#
# Una línea por dato. Lo que se repite (commits, áreas, conflictos y
# paquetes que faltan) va en varias líneas con la misma clave. Un commit es:
#   commit=<hash corto>␉<fecha unix>␉<autor>␉<asunto>
status() {
    emit checked "$(date +%s)"

    if ! locate; then
        emit error "$ERROR"
        emit error_text "$ERROR_TEXT"
        return 0
    fi

    emit repo "$REPO"
    emit branch "$BRANCH"
    emit upstream "$UPSTREAM"
    emit remote_url "$(git_ remote get-url "$REMOTE" 2>/dev/null)"

    if fetch; then
        emit fetch ok
    else
        # Se sigue: lo de abajo es lo que se sabía de la última búsqueda.
        emit fetch failed
        emit fetch_error "$FETCH_ERROR"
    fi

    emit current "$(git_ rev-parse --short HEAD)"
    emit current_date "$(git_ log -1 --format=%ct HEAD)"
    emit current_subject "$(git_ log -1 --format=%s HEAD)"
    emit latest "$(git_ rev-parse --short '@{u}')"
    emit latest_date "$(git_ log -1 --format=%ct '@{u}')"
    emit behind "$(git_ rev-list --count 'HEAD..@{u}')"
    emit ahead "$(git_ rev-list --count '@{u}..HEAD')"

    git_ log --format='commit=%h%x09%ct%x09%an%x09%s' 'HEAD..@{u}' | head -n 100
    # Desde donde se separaron: si tu copia tuviera commits propios, sus
    # archivos no cuentan como "lo que llega".
    areas_of "$(git_ merge-base HEAD '@{u}')" '@{u}' | sed 's/^/area=/'
    conflicts | sed 's/^/conflict=/'

    # Lo que pide el install.sh de AHORA y no tienes (tras un update que
    # agregó paquetes, hasta que corras ./install.sh). "repo x", "aur x"
    # o "plugin x" (de Hyprland: hyprglass).
    "$DOTFILES/install.sh" --missing 2>/dev/null | sed 's/^/missing=/'
}

# ── --apply ───────────────────────────────────────────────────────────

# El avance, para la shell. Se escribe encima (no con un archivo nuevo y
# mv): FileView vigila el archivo, y un mv lo cambiaría por otro que ya no
# vigila.
write_state() {
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$@" > "$STATE_FILE"
}

# Un paso del avance: en qué va y qué tan llena va la barra (0 a 100). Son
# pasos de verdad, no un reloj: si uno tarda, la barra espera ahí.
# Sin el número, la barra se queda donde iba.
FROM="" COUNT=0 PROGRESS=0
step() {
    PROGRESS="${2:-$PROGRESS}"
    write_state "state=$1" "progress=$PROGRESS" "from=$FROM" "count=$COUNT" "at=$(date +%s)" "reopen=$REOPEN"
}

# Se queda en "failed" con el motivo (una palabra) y la explicación.
abort() {
    local reason="$1" text="$2"
    write_state "state=failed" "reason=$reason" "text=$text" "at=$(date +%s)" "reopen=$REOPEN"
    fail "$text"
    exit 1
}

shell_running() {
    pgrep -x qs >/dev/null || pgrep -x quickshell >/dev/null
}

# pkill qs; qs -d, con dos cuidados: esperar a que la vieja de verdad se
# cierre (si no, la nueva arranca junto a ella) y solo si había una
# corriendo en una sesión gráfica.
restart_shell() {
    if ! shell_running || [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
        return 0
    fi

    say "Reiniciando la shell (pkill qs; qs -d)"
    pkill -x qs; pkill -x quickshell

    for _ in $(seq 50); do
        shell_running || break
        sleep 0.1
    done
    if shell_running; then
        pkill -9 -x qs; pkill -9 -x quickshell
        sleep 0.3
    fi

    # 9>&-: el candado (lock_update) no se hereda, o la shell nueva se quedaría
    # con él y ya no se podría volver a actualizar.
    # MALLOC_CONF: ver hypr/hyprland.lua, donde arranca al iniciar sesión.
    if MALLOC_CONF=thp:never qs -d >/dev/null 2>&1 9>&-; then
        ok "shell reiniciada"
    else
        warn "qs -d falló: arráncala a mano con qs -d"
    fi
}

REOPEN=0
AUTH=0

# Los paquetes de los repos que va a necesitar la versión que llega y no tienes.
# Se le pregunta al install.sh de GitHub, no al de ahora: así basta con pedir la
# contraseña una vez, al principio.
incoming_packages() {
    local tmp
    tmp="$(mktemp -d)" || return 0
    if git_ show '@{u}:install.sh' > "$tmp/install.sh" 2>/dev/null; then
        bash "$tmp/install.sh" --missing 2>/dev/null \
            | sed -nE 's/^repo ([A-Za-z0-9][A-Za-z0-9@._+-]*)$/\1/p'
    fi
    rm -rf -- "$tmp"
}

# Instala paquetes de los repos con tu contraseña. $1 y $2: de dónde a dónde va
# la barra mientras tanto. Devuelve lo que diga pkexec o pacman.
#
# pacman va SIN -y ni -u: actualizar todo Arch sin que lo veas no es cosa de un
# botón. Si la base de datos está vieja y falla, se dice, y ./install.sh sí lo
# hace, enseñándote la lista antes.
pacman_with_password() {
    local from="$1" to="$2"
    shift 2
    say "Paquetes: $*"
    # Sin límite de tiempo: cortar a pacman a la mitad rompe cosas.
    pkexec /usr/bin/pacman -S --needed --noconfirm --noprogressbar -- "$@" 2>&1 \
        | while IFS= read -r line; do
            printf '%s\n' "$line"
            # "(2/4) installing fuse3..."
            if [[ "$line" =~ ^\(([0-9]+)/([0-9]+)\)\ installing ]]; then
                step packages $((from + (to - from) * BASH_REMATCH[1] / BASH_REMATCH[2]))
            else
                step packages
            fi
        done
    return "${PIPESTATUS[0]}"
}

# Tu contraseña, como en macOS antes de instalar. La pide polkit (pkexec) y la
# ventana es la de la shell: este script nunca la ve.
#
# Git no necesita ser root, así que sin paquetes por instalar solo confirma que
# eres tú: se autoriza `true`, que no hace nada. Con paquetes, el permiso es
# para pacman y nada más.
#
# Si pacman falla, los paquetes salen en Ajustes como pendientes y el update
# sigue.
authorize() {
    local packages=() code
    mapfile -t packages < <(incoming_packages)
    step authorizing 0

    if (( ${#packages[@]} == 0 )); then
        pkexec /usr/bin/true
        code=$?
    else
        pacman_with_password 2 10 "${packages[@]}"
        code=$?
    fi

    # 126: cerraste la ventana. 127: contraseña mal, o no hay quien la pida.
    case "$code" in
        0)   ok "autorizado" ;;
        126) write_state "state=cancelled" "at=$(date +%s)" "reopen=0"
             warn "cancelado: no se cambió nada"
             exit 4 ;;
        127) abort auth "No se pudo comprobar tu contraseña. No se cambió nada." ;;
        *)   warn "pacman no pudo instalar: ${packages[*]} (corre ./install.sh)" ;;
    esac
}

# Un update a la vez: si ya hay uno (dos clics, o la terminal y Ajustes), el
# segundo se va sin tocar nada.
#
# El candado dura lo que siga abierto el descriptor 9, y los programas que
# arrancan desde aquí lo heredan: los que se quedan vivos (la shell, el
# vigilante del portapapeles) van con 9>&-. El archivo se llamaba "lock"; tiene
# otro nombre porque las shells que arrancó el update.sh de antes aún lo tienen
# tomado, y con el mismo nombre no se podría actualizar hasta reiniciarlas.
lock_update() {
    mkdir -p "$STATE_DIR"
    exec 9>"$STATE_DIR/update.lock"
    if ! flock -n 9; then
        fail "ya hay una actualización en curso"
        exit 3
    fi
}

# ── --packages ────────────────────────────────────────────────────────
#
# Los paquetes de los repos que pide install.sh y no tienes, sin esperar a que
# haya un update: por si se instaló de noche, desde la terminal, o pacman falló.
# Al final se reinicia la shell: varios programas los busca solo al arrancar.
packages() {
    lock_update
    step authorizing 0

    local missing=() code
    mapfile -t missing < <("$DOTFILES/install.sh" --missing 2>/dev/null | sed -n 's/^repo //p')

    if (( ${#missing[@]} )); then
        pacman_with_password 5 90 "${missing[@]}"
        code=$?
        case "$code" in
            0)   ok "instalados" ;;
            126) write_state "state=cancelled" "at=$(date +%s)" "reopen=0"
                 warn "cancelado: no se instaló nada"
                 exit 4 ;;
            127) abort packages "No se pudo comprobar tu contraseña. No se instaló nada." ;;
            *)   abort packages "pacman no pudo instalarlos. Casi siempre es porque tu lista de paquetes está vieja: corre ./install.sh, que la pone al día y te enseña qué cambia." ;;
        esac
        step restarting 95
        restart_shell
    fi

    write_state "state=current" "at=$(date +%s)" "reopen=$REOPEN"
    ok "listo"
}

apply() {
    lock_update

    (( AUTH )) && step authorizing 0 || step fetching 10
    locate || abort "$ERROR" "$ERROR_TEXT"
    FROM="$(git_ rev-parse --short HEAD)"
    COUNT="$(git_ rev-list --count 'HEAD..@{u}')"

    # No se pide la contraseña para algo que de todos modos no se puede.
    if (( AUTH && COUNT > 0 )) && [[ -z "$(conflicts)" && "$(git_ rev-list --count '@{u}..HEAD')" == 0 ]]; then
        authorize
    fi

    step fetching 10
    say "Buscando en $REMOTE ($UPSTREAM)"
    fetch_with_progress || abort fetch "No se pudo conectar con GitHub: $FETCH_ERROR"

    local behind ahead
    behind="$(git_ rev-list --count 'HEAD..@{u}')"
    ahead="$(git_ rev-list --count '@{u}..HEAD')"

    if (( ahead > 0 )); then
        abort diverged "Tu copia tiene $ahead commit(s) que no están en GitHub. Súbelos (git push) o descártalos antes de actualizar."
    fi

    if (( behind == 0 )); then
        write_state "state=current" "at=$(date +%s)" "reopen=$REOPEN"
        ok "ya estás al día"
        return 0
    fi

    local blocked
    blocked="$(conflicts | paste -sd ' ' -)"
    if [[ -n "$blocked" ]]; then
        abort local-changes "Tienes cambios sin guardar en archivos que el update también cambia: $blocked. Guárdalos con git stash o súbelos antes."
    fi

    local from to
    from="$(git_ rev-parse --short HEAD)"
    COUNT="$behind"
    step installing 45

    say "Instalando $behind cambio(s)"
    local output
    if ! output="$(git_ merge --ff-only --quiet '@{u}' 2>&1)"; then
        abort merge "git no pudo avanzar: $(printf '%s\n' "$output" | grep -v '^\s*$' | tail -n1)"
    fi
    to="$(git_ rev-parse --short HEAD)"
    ok "$from → $to"
    step installing 60

    local areas
    areas="$(areas_of "$from" "$to")"

    # El install.sh de aquí ya es el NUEVO: si agregó enlaces, se crean.
    if "$DOTFILES/install.sh" --links >/dev/null 2>&1; then
        ok "enlaces"
    else
        warn "install.sh --links falló: córrelo a mano para ver por qué"
    fi
    step installing 80

    local missing=()
    mapfile -t missing < <("$DOTFILES/install.sh" --missing 2>/dev/null)
    (( ${#missing[@]} )) && warn "falta: ${missing[*]} (corre ./install.sh)"

    if grep -qx hyprland <<<"$areas" && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        hyprctl reload >/dev/null 2>&1 && ok "Hyprland recargado"
    fi

    # Lo que arranca el autostart de Hyprland no se vuelve a arrancar con
    # `hyprctl reload`: el vigilante del portapapeles se pone al día aquí.
    local watch="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/data/clipboard/watch.sh"
    if [[ -n "${WAYLAND_DISPLAY:-}" && -f "$watch" ]]; then
        local said
        if said="$(sh "$watch" 2>&1 9>&-)"; then ok "$said"; else warn "$said"; fi
    fi

    local lines=("state=done" "from=$from" "to=$to" "count=$behind" "at=$(date +%s)" "reopen=$REOPEN")
    local entry
    for entry in $areas; do lines+=("area=$entry"); done
    for entry in "${missing[@]}"; do lines+=("missing=$entry"); done

    # "restarting" primero: es lo último que ve la shell vieja.
    write_state "state=restarting" "progress=95" "${lines[@]:1}"
    restart_shell
    write_state "${lines[@]}"
    ok "listo"
}

# ── Sin opciones: en la terminal ──────────────────────────────────────

interactive() {
    local yes="$1"

    locate || { fail "$ERROR_TEXT"; exit 1; }
    say "Buscando en $REMOTE ($UPSTREAM)"
    fetch || { fail "No se pudo conectar con GitHub: $FETCH_ERROR"; exit 1; }

    local behind
    behind="$(git_ rev-list --count 'HEAD..@{u}')"
    if (( behind == 0 )); then
        ok "ya estás al día ($(git_ rev-parse --short HEAD))"
        exit 0
    fi

    say "$behind cambio(s) nuevo(s):"
    git_ log --format='   %C(yellow)%h%Creset %s %C(dim)(%cr)%Creset' 'HEAD..@{u}' | head -n 30
    echo

    if ! $yes; then
        local answer=""
        read -r -p "$(printf '\033[1;35m ?\033[0m ¿Instalar? [s/N] ')" answer || true
        [[ "$answer" =~ ^[sSyY] ]] || exit 0
    fi

    apply
}

main() {
    local mode="interactive" yes=false arg
    for arg in "$@"; do
        case "$arg" in
            --status)  mode=status ;;
            --apply)   mode=apply ;;
            --packages) mode=packages ;;
            --reopen)  REOPEN=1 ;;     # lo pone Ajustes: reabrirse al terminar
            --auth)    AUTH=1 ;;       # también: pedir tu contraseña antes
            --yes|-y)  yes=true ;;
            -h|--help) sed -n '3,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
            *)         fail "opción desconocida: $arg"; exit 2 ;;
        esac
    done

    case "$mode" in
        status)
            status
            ;;
        apply|packages)
            # Sin terminal (lo lanzó la shell), todo va a un log: la shell se
            # cierra a medio camino, y escribir en su tubo ya cerrado mataría
            # este script con SIGPIPE.
            if [[ ! -t 1 ]]; then
                mkdir -p "$STATE_DIR"
                exec >>"$LOG_FILE" 2>&1
                echo "── $(date '+%F %T')"
            fi
            trap '' HUP PIPE
            "$mode"
            ;;
        *)
            interactive "$yes"
            ;;
    esac
}

# En una sola línea, y con exit: bash lee los scripts poco a poco, y el
# merge puede cambiar ESTE archivo mientras corre. Así ya leyó todo antes.
main "$@"; exit $?
