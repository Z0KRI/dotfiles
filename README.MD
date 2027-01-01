# dotfiles

Mi escritorio en Arch Linux: **Hyprland** (config Lua) con una shell propia en
**Quickshell** al estilo macOS — barra de menús, isla dinámica, Spotlight,
Centro de control y Ajustes —, con el iPhone conectado por **BlueFerry**, las
AirPods manejados con **LibrePods**, los teclados (el Apple, el Dell, el ROG…)
integrados a la shell y **Taildrop** (Tailscale) como AirDrop.

Los mismos archivos sirven en la PC de casa y en la del trabajo; lo que cambia
entre máquinas vive en `hypr/hosts/`.

## Instalar

```bash
git clone https://github.com/Z0KRI/dotfiles.git ~/Projects/dotfiles
cd ~/Projects/dotfiles
./install.sh                 # paquetes + enlaces + servicios
./install.sh --blueferry     # opcional: iPhone (notificaciones y mensajes); también lo actualiza
./install.sh --calls         # opcional: contestar llamadas del iPhone (oFono)
./install.sh --airpods       # opcional: AirPods (control de ruido y batería)
./install.sh --taildrop      # opcional: enciende Taildrop, tu AirDrop con Tailscale (recibir y enviar)
./install.sh --gdrive        # opcional: conecta tu Google Drive como carpeta, tu iCloud Drive
./install.sh --check         # revisar qué falta, sin cambiar nada
```

`install.sh` usa `pacman` (y `paru`/`yay` para el AUR), pide `sudo` solo cuando
hace falta y se puede correr las veces que quieras. Lo que encuentra en
`~/.config` y no es un enlace suyo lo mueve a `~/.dotfiles_backup/<fecha>/`.

| Enlace | Apunta a |
|---|---|
| `~/.config/hypr` | `hypr/` |
| `~/.config/quickshell` | `quickshell/` |
| `~/.local/share/applications/quickshell-settings.desktop` | `applications/` |
| `~/.local/share/fonts/dotfiles/*.ttf` | `fonts/` |
| `~/.config/systemd/user/taildrop.service` | `systemd/` |
| `~/.local/share/nautilus-python/extensions/taildrop.py` | `nautilus/` |
| `~/.config/systemd/user/gdrive@.service` | `systemd/` |

Cada paquete de `install.sh` lleva al lado el archivo que lo usa. Si quitas algo
de la config, quita su paquete.

## Actualizar

Lo que subas a GitHub llega a tus otros equipos desde **Ajustes › General ›
Actualización de software** (también avisa debajo de tu perfil y en el menú de
Arch), o desde una terminal:

```bash
./update.sh            # busca, te enseña los cambios y pregunta
./update.sh --yes      # sin preguntar
```

Solo avanza (`git merge --ff-only`): si tu copia tiene commits sin subir, o
cambios sin guardar en archivos que llegan nuevos, se detiene y dice por qué.
Después corre `./install.sh --links`, recarga Hyprland si cambió `hypr/` y
reinicia la shell (`pkill qs; qs -d`).

Al encender el equipo se busca solo, y si hay algo nuevo llega una notificación;
tócala para ver qué trae. Se apaga en la ⓘ de «Actualizaciones automáticas».

Con **Actualizar ahora**, Ajustes te pide antes tu contraseña, como macOS, y
una barra enseña en qué paso va. Con ese permiso instala los paquetes de los
repos oficiales que falten, también los de Drive y Taildrop (`pacman -S
--needed`, sin actualizar el resto del sistema).

**Actualizar esta noche** lo deja para la madrugada (entre las 2:00 y las 5:00,
si el equipo está encendido; si no, la noche siguiente). No pide contraseña, así
que no instala paquetes; `./update.sh` desde la terminal, tampoco.

Si falta alguno, la misma página lo dice y lo instala con **Instalar**. Los del
AUR van siempre desde la terminal, con `./install.sh`, para que los revises.

También avisa si falta el plugin de Liquid Glass en vivo (hyprglass): nunca se
instaló, o Hyprland se actualizó y hay que recompilarlo. Te da el comando para
la terminal: `./install.sh --hyprglass`. Con Liquid Glass apagado no avisa.

## Estructura

```
hypr/
├── hyprland.lua                 entrada: solo carga módulos + autostart
├── theme/config/
│   ├── programs.lua             terminal, gestor de archivos, comandos de la shell
│   ├── keybindings.lua          atajos
│   ├── look_feel.lua            bordes, sombras, animaciones
│   ├── workspace_windows_rules.lua
│   └── workspaces.lua           primario por monitor + fullscreen automático
└── hosts/
    ├── init.lua                 carga hosts/<hostname>.lua o, si no existe, default.lua;
    │                            después, hosts/displays.lua y hosts/keyboard.lua si existen
    ├── displays.lua             lo escribe Ajustes › Pantallas (por máquina, no se sube)
    ├── keyboard.lua             lo escribe Ajustes › Teclado (distribución por teclado; no se sube)
    └── default.lua              respaldo y plantilla (un monitor, teclado latam)

quickshell/                      capas, como en S.I.R.A:
├── core/                        componentes (atoms → templates), tema y utilidades
├── data/                        lo único que habla con el sistema (Pipewire, BlueZ, hyprctl…)
├── domain/                      las reglas (qué se muestra, cuándo, cómo se guarda)
├── modules/                     las features: bar, island, launcher, clipboard, mission, wallpaper, settings, capture, keys, shortcuts, polkit, lock
└── lock-preview.qml             la pantalla de bloqueo en una ventana, sin bloquear (para diseñarla)

blueferry/                       llamadas del iPhone: oFono + WirePlumber (opcional)
applications/                    el .desktop de Ajustes
polkit/                          la regla que deja cambiar la zona horaria sin contraseña
fonts/                           SF Symbols (íconos de la shell, SFShellSymbols)
```

Regla de dependencias de la shell: `modules → domain → data`, y todos pueden
usar `core`. `core` no conoce a nadie.

## Usuarios y grupos

**Ajustes › Usuarios y grupos**: las cuentas de este equipo, como en macOS. La
**ⓘ** de cada una cambia su contraseña, la hace administradora (el grupo
`wheel`) o la elimina. También se crean grupos y se elige quién está en ellos.

Los cambios piden la contraseña de un administrador. Los hace AccountsService,
el servicio que usan GDM y GNOME; `quickshell/data/users/users.py` es lo único
que habla con él.

- **Tu contraseña** pide la actual, y cambia también la del llavero.
- **Al eliminar** una cuenta puedes guardar su carpeta en
  `/home/Usuarios eliminados` (solo la abre root), dejarla o borrarla.
- **Iniciar sesión automáticamente** deja entrar sin contraseña a quien encienda
  el equipo, y el llavero se queda cerrado hasta que escribas la tuya.
- Una cuenta nueva entra a una sesión limpia: estos dotfiles son por usuario.

## Taildrop (tu AirDrop)

Con `./install.sh --taildrop` (y `tailscale up` la primera vez):

- **Recibir:** lo que te mandes desde el iPhone (Compartir › Tailscale), la
  laptop u otra PC cae en Descargas, y la isla te avisa con *Abrir* y
  *Mostrar en carpeta*. Se enciende y se apaga desde el Centro de control.
- **Enviar:** arrastra archivos al centro de arriba de la pantalla, o clic
  derecho › *Enviar con Tailscale…* en Nautilus. La isla se abre con tus
  dispositivos; suelta o haz clic en uno.
- **Carpetas:** viajan como `Fotos (carpeta).zip` y la computadora que las
  recibe las descomprime sola en Descargas. Al iPhone o a Windows les llega
  el .zip.

Si la terminal dice `client version "…" != tailscaled server version "…"`,
Tailscale se actualizó y el demonio sigue con la versión vieja:
`sudo systemctl restart tailscaled` (`./install.sh --check` también lo avisa).

## Google Drive (tu iCloud Drive)

Con `./install.sh --gdrive` tu Drive queda en `~/GoogleDrive` y en la barra
lateral de Archivos. Funciona como iCloud Drive con "optimizar almacenamiento":

- **Abrir** un archivo lo descarga; la segunda vez ya es local.
- **Guardar** escribe en local y se sube solo unos segundos después.
- Lo que no has abierto **no ocupa disco**. La caché (`~/.cache/rclone`) tiene
  un tope de 10 GB y suelta lo que menos usas.
- Los Documentos, Hojas y Presentaciones de Google se ven como `.docx`,
  `.xlsx` y `.pptx`.
- **Sin internet** solo se abre lo que ya está en la caché.

Por dentro es [rclone](https://rclone.org/drive/) montado con FUSE:
`systemd/gdrive@.service` (uno por cuenta) corre `quickshell/data/gdrive/gdrive-mount.sh`.

**Conectar tu cuenta.** Google pide registrar tu propia app (gratis, una sola
vez): de ahí salen un ID de cliente y un secreto. La que rclone comparte entre
todos sus usuarios se está retirando. `--gdrive` te enseña los pasos y te
conecta. Si dices que no, lo haces cuando quieras en **Ajustes › Cuentas de
internet › Añadir cuenta…**; el botón **?** abre la guía completa
(`quickshell/data/gdrive/guia.html`).

**Credenciales.** Tu contraseña de Google nunca pasa por aquí: inicias sesión
en el navegador y Google le da a rclone un token, que queda en
`~/.config/rclone/rclone.conf` (solo tú lo lees, y `.gitignore` lo excluye por
si acaso). Cada equipo inicia sesión por su cuenta. Quien copie ese archivo
entra a tu Drive hasta que le quites el acceso en
<https://myaccount.google.com/permissions>.

**Cifrar el token (opcional).** `--gdrive` te lo pregunta; conviene en una
laptop o si el disco no tiene LUKS. La contraseña se crea al azar en cada equipo
y se guarda en el llavero, que GDM abre cuando entras con tu contraseña (con
huella no: Drive se monta cuando lo desbloquees). No cifra los archivos que ya
abriste, que están en `~/.cache/rclone`. Para quitarlo:

```bash
systemctl --user stop gdrive@gdrive
RCLONE_PASSWORD_COMMAND="secret-tool lookup service rclone-config" rclone config encryption remove
systemctl --user start gdrive@gdrive
```

```bash
systemctl --user status gdrive@gdrive        # ¿está montado?
journalctl --user -u gdrive@gdrive -f        # qué sube y qué baja
systemctl --user edit gdrive@gdrive          # Environment=GDRIVE_CACHE_SIZE=20G
```

**En Ajustes › Cuentas de internet** están las cuentas vinculadas a este equipo:
Google Drive, Tailscale y los CLI de IA con sesión. Ahí agregas más cuentas de
Drive (la segunda reusa tu app; cada una tiene su carpeta, como
`~/GoogleDrive-trabajo`) y las desvinculas. Desvincular quita el token y las
copias de este equipo, no borra nada de tu Drive, y se niega si queda algo por
subir. Una cuenta conectada está siempre montada: no hay interruptor.

`~/GoogleDrive` es un enlace a `~/.local/share/gdrive/gdrive` y solo existe
mientras está montado. Si se montara directo ahí, Nautilus lo trataría como una
USB, con un botón de expulsar que la deja vacía. Cada cuenta es una copia de
`gdrive@.service` con el nombre de su remoto.

Falta: ver qué se está subiendo y "mantener siempre en este equipo".

## Una máquina nueva

`hypr/hosts/<hostname>.lua` no se sube al repo (monitores y cosas de cada
equipo). Sin él se carga `default.lua`. Para tener el tuyo:

```bash
cp hypr/hosts/default.lua "hypr/hosts/$(cut -d. -f1 /etc/hostname).lua"
hyprctl monitors        # nombres para hl.monitor y ws.primario
```

## Atajos

| Atajo | Qué hace |
|---|---|
| `SUPER + Espacio` | Spotlight: apps, archivos y web |
| `SUPER + SHIFT + V` | el portapapeles, en la esquina de abajo (pega en la ventana donde estabas) |
| `SUPER + ,` | Ajustes |
| `SUPER + Enter` / `SUPER + E` | terminal / archivos |
| `SUPER + Q` | cerrar ventana (si el workspace queda vacío, vuelve al 1) |
| `CTRL + SUPER + F` | pantalla completa en un workspace propio (otra vez: la regresa) |
| `SUPER + V` | flotar / desflotar |
| `CTRL + ←/→` | workspace anterior / siguiente |
| `CTRL + ↑` | Mission Control |
| `SUPER + ALT + 1…0` | mandar la ventana al workspace 1…10 |
| `SUPER + S` / `SUPER + ALT + S` | scratchpad: ver / mandar ventana |
| `SUPER + SHIFT + 3` | captura del monitor (Imágenes/Capturas + portapapeles) |
| `SUPER + SHIFT + S` | captura de zona |
| `SUPER + flechas` / `+ SHIFT` | mover el foco / intercambiar ventanas |
| `SUPER + SHIFT + Q` | salir de Hyprland |
| `CTRL + SUPER + Q` / `SUPER + L` | bloquear la pantalla |
| `F1` / `F2` (teclado Apple) | brillo, con su nivel en la isla |
| `F3` (Mission Control) | Mission Control |
| `F4` (Launchpad) | Spotlight en Aplicaciones; la lupa de los de 2021, la búsqueda general |
| `F7` / `F8` / `F9` | anterior / reproducir-pausar / siguiente |
| `F10` / `F11` / `F12` | silencio / bajar / subir volumen |

Las teclas F son las del teclado Apple: su driver convierte la fila de arriba
en brillo, música y volumen. En el Dell, el ROG o cualquier otro, F1–F12
siguen siendo F1–F12; si traen teclas de música o volumen propias (en muchos,
con Fn), también sirven. Con "Usar F1, F2… como estándar" (Ajustes › Teclado)
en el Apple salen con `fn`.

Con Spotlight abierto (sale del borde de abajo; el mejor resultado queda
justo encima del campo, así que `↑` sube por la lista):

| Atajo | Qué hace |
|---|---|
| `SUPER + 1 / 2` (o `CTRL`) | Aplicaciones / Archivos (otra vez: Todo) |
| `SUPER + 3` (o `CTRL`) | cerrar Spotlight y abrir el portapapeles |
| `Tab` / `SHIFT + Tab` | modo siguiente / anterior (Todo, Apps, Archivos) |
| `Enter` | abrir (si la app ya tiene ventana, va a ella) · buscar |
| `CTRL + Enter` | abrir otra ventana · mostrar en carpeta |
| `Retroceso` (campo vacío) | volver a Todo |
| `> comando` | ejecutar un comando |
| `Esc` | borrar lo escrito; con el campo vacío, cerrar |

Con el portapapeles abierto:

| Atajo | Qué hace |
|---|---|
| `Enter` · doble clic | pegar en la ventana donde estabas (o solo copiar, según Ajustes) |
| `CTRL + Enter` · botón ⧉ de la fila | solo copiar |
| clic derecho | Pegar, Copiar, Abrir en el navegador, Abrir, Mostrar en la carpeta, Enviar con Taildrop, Eliminar (según qué sea) |
| `⋯` | pausar el historial, borrarlo, Ajustes |
| `SHIFT + Supr` | borrar esa entrada |
| `Esc` | cerrar el menú; si no hay, borrar lo escrito; con el campo vacío, cerrar |

## El marco

La barra de menús ya no flota: es un **marco** negro de 6 px alrededor de cada
pantalla, con las esquinas de adentro redondeadas, del que cuelgan las piezas
de la shell. Es la dirección "C · Marco" del lienzo de diseño *Shell orgánica*.

- **Dos pestañas** bajan del borde de arriba hasta 38 px (6 del marco + 32 de
  la barra): la izquierda con el logo de Arch y la app activa; la derecha con
  Spotlight, el Centro de control y el reloj. Donde se unen
  al marco, la curva es cóncava (un "ala" de 14 px), como la de la isla.
- **La isla** cuelga del marco entre las dos, a la misma altura.
- **El Centro de control** crece desde la pestaña derecha;
  **el menú del sistema** sale del borde izquierdo, a media pantalla. Los dos
  abren con el mismo rebote que la isla y se cierran con un clic afuera o `Esc`.
- **Las notificaciones** se abren con **el reloj**, como en macOS: entran
  deslizándose desde el borde derecho y **flotan encima de las ventanas**, sin
  quitarles espacio, cada pieza con su liquid glass. Van agrupadas por app (las
  del iPhone, aparte): una pila por app, con láminas detrás y "N notificaciones
  más"; tocarla la despliega, con "Mostrar menos" y una × que borra las de esa
  app. Tocar una la abre; su × la descarta; los mensajes del iPhone se
  responden ahí mismo. Debajo, los widgets: No molestar y el calendario. Solo
  lo que se ve recibe el ratón. No es un menú: se cierra con el reloj, no con
  un clic afuera.
- **Spotlight** sale del borde de abajo, al centro, y **el portapapeles** de la
  esquina de abajo a la derecha (junto al panel de notificaciones, si está
  abierto). Comparten ese borde: abrir uno cierra el otro. El portapapeles
  enseña la información como el de macOS Tahoe: cada fila con el ícono de lo
  que es (o la miniatura), la insignia de la app de la que vino, y debajo
  "Tipo · Copiado 10:07". La hora y la app las apunta `store.sh`, el
  vigilante que arranca Hyprland en lugar de `wl-paste --watch cliphist
  store` (lo pone `watch.sh`, que también corren `install.sh` y `update.sh`:
  un vigilante nuevo entra sin cerrar sesión). Lo que coincide también sale en Spotlight, en su sección.
- **Mission Control** (`F3` en el teclado Apple, `CTRL + ↑` en cualquiera) sale
  del mismo borde, con una tarjeta vertical por escritorio del monitor: el
  fondo de pantalla, sus ventanas (ícono y nombre de cada app) y abajo las
  apps unidas con « + ». Si ninguno está vacío, al final hay uno vacío para
  estrenar. Clic o `Enter` te lleva; la pantalla de atrás se oscurece.
- **El fondo de pantalla** lo pinta la shell (con un fundido al cambiar), el
  mismo en todos los monitores. Los fondos son **las imágenes de
  `~/Pictures/Wallpapers`**: lo que pongas o quites ahí aparece o desaparece
  del selector solo, sin reiniciar nada. El selector es el mismo cajón de
  tarjetas que Mission Control y se abre desde el menú del sistema › «Fondo de
  pantalla…» (o Ajustes › Apariencia). Elegir uno lo pone al momento; `← →`
  recorren. Con la carpeta vacía se ve el fondo de Hyprland.
- Los cuatro de abajo (Spotlight, portapapeles, Mission Control y fondos)
  comparten el borde: abrir uno cierra el que estuviera.
- **Ocultar automáticamente** (Ajustes › Barra de menús) guarda las pestañas en
  el marco; al acercar el mouse al borde salen como una barra sólida de lado a
  lado. En **pantalla completa** el marco se va.

- **Ventanas flotantes**: acerca el cursor a cualquiera de sus cuatro
  esquinas y sale un arco blanco que la abraza, como en macOS; arrástralo para
  cambiar el tamaño (la esquina contraria se queda quieta, y si la app tiene
  un tamaño mínimo, la ventana se detiene ahí). Lo hace la shell
  (`modules/resize`): Hyprland no avisa cuándo se mueve una flotante, así que
  mientras haya alguna se relee su posición cada 400 ms. El arco sigue el
  redondeo de `look_feel.lua` (`Theme.resize.windowRounding`: si cambias uno,
  cambia el otro). Las tiled se siguen redimensionando con `SUPER` + clic
  derecho.

- **Bloq Mayús**, como en macOS Sonoma: mientras está activado, una pastilla
  azul con ⇪ debajo del cursor de texto, que lo sigue al escribir. Nunca
  junto al puntero ni en otro lado: si no se sabe dónde está el cursor, no
  sale. Se sabe de dos formas:
  - `data/input/caps-caret.c` se presenta como método de entrada
    (input-method-v2), y la pastilla
    es su ventana emergente, la que Hyprland pega al cursor de las apps que
    usan text-input (GTK, Qt, Ghostty, y también Chrome, Code y los demás
    Electron: esos esperan un acuse antes de decir dónde está su cursor, y
    caps-caret se lo da). No toca lo que escribes. Se compila
    solo al arrancar la shell (`caps-caret.sh`, en `~/.cache/dotfiles`).
  - `data/input/caps-focus.py` pregunta por accesibilidad (AT-SPI) en las
    apps que por text-input no lo dicen bien: Code (necesita
    `"editor.accessibilitySupport": "on"`, que `install.sh` agrega a tu
    `settings.json` si falta) y Zen. También dice dónde está
    un popover de GTK4 (Renombrar en Archivos), porque ahí Hyprland deja la
    pastilla corrida justo esa distancia.

  La shell enciende la accesibilidad del sistema al arrancar: las apps que
  ya estaban abiertas la notan al reiniciarlas. Warp no dice dónde está su
  cursor por ninguna de las dos. Si usas fcitx5 o ibus, ellos tienen el
  lugar de método de entrada y solo sale en Code y Zen.

- **Autocorrección**, como la de macOS: al escribir mal una palabra sale debajo
  del cursor la buena, y con el espacio se cambia (o con un clic en ella).
  Retroceso justo después (en 3 segundos) ofrece volver a la tuya, como en el
  iPhone: sale la burbuja con lo que escribiste y una flecha, y otro Retroceso
  (o un clic en ella) la devuelve; si sigues escribiendo, la corrección se
  queda. La que recuperas no se vuelve a cambiar hasta reiniciar la shell; no
  se guarda, porque casi siempre es que la corrección no era la que querías. Para que la aprenda para siempre, la ×
  de la burbuja. Se apaga, y se olvidan las aprendidas, en Ajustes › Teclado.
  - La hace el mismo `caps-caret.c`: solo puede haber un método de entrada.
    Mientras está encendida lo es todo el tiempo, así que fcitx5 o ibus no
    pueden estar a la vez.
  - `data/input/autocorrect.c` decide: hunspell dice qué palabras existen (en
    español y en inglés) y `words/es-en.txt`, cuáles se usan más. Las que
    escribes seguido y no son de diccionario van en `words/extra.txt`.
  - No corrige en contraseñas, correos ni direcciones, en terminales y editores
    de código (`domain/input/Autocorrect`), ni en las apps que no dicen qué
    hay escrito o dónde está el cursor (muchas de Electron).
  - No alcanza a corregir la última palabra si mandas el mensaje con Enter: el
    cambio se hace con el espacio, porque la shell nunca captura el teclado.
  - Cada cambio se pide **una sola vez** y luego se mira si quedó bien. Zen
    (Firefox) cambia la palabra al instante, pero no lo cuenta hasta la
    tecla siguiente; antes eso se leía como "no lo hizo", se pedía otra vez y
    se hacía doble («Me ggustaría»). Si el resultado sale dudoso (moviste el
    cursor, la app no hizo el cambio), no corrige nada hasta que paras de
    teclear un segundo. Si es un texto que no se explica, en esa app no se
    vuelve a corregir hasta reiniciar la shell.
  - Una tecla pegada al espacio (menos de ~10 ms, más rápido de lo que teclea
    una persona) le llega a Zen antes que el cambio y la palabra sale revuelta.
    El método de entrada no lo puede evitar: el cambio ya salió.
  - Para ver qué cuenta cada app: `pkill qs; CAPS_CARET_DEBUG=1 qs -d` y mira
    `$XDG_RUNTIME_DIR/caps-caret-debug.log`. Ahí queda lo que escribes (solo
    lo lees tú); reinicia sin la variable al terminar. Para dejarla siempre
    encendida en una máquina: `hl.env("CAPS_CARET_DEBUG", "1")` en su
    `hypr/hosts/<equipo>.lua`. El registro está en la RAM (se borra al apagar)
    y al pasar de 4 MB pasa a `.log.1`: nunca ocupa más de ~8 MB.

- **Uso de IA**: a media altura del borde derecho, una tira que sale lo mismo
  que la barra y la isla, con un anillo por cada CLI de IA que tengas
  **instalado y con sesión iniciada** (Claude Code, Codex, Gemini), con su
  logo adentro (`fonts/tools/brand-icons.json`). El anillo
  enseña el límite más lleno de ese CLI y su color, qué tan lleno va (verde,
  amarillo, naranja). Al pasar el cursor sale un globo con todos sus límites y
  cuándo se reinician. Con un solo CLI lleva debajo cuánto falta.
  - **Cuándo sale**: cada anillo, solo mientras su CLI está corriendo o con el
    navegador en su página (Claude, ChatGPT o Gemini; se reconoce por el
    título de la ventana). Sin nada de eso, ni sale ni consulta nada.
  - **En pantalla completa** se esconde y se asoma al llevar el cursor a su
    lugar en el borde, como la isla. También se guarda mientras el Centro de
    control, las notificaciones o el portapapeles ocupan ese borde.
  - **Los números** los trae `data/ai/ai-usage.py`, cada 5 min mientras hacen
    falta, de donde los lee cada CLI y con su propia sesión. Si una lectura
    falla se usa la anterior, hasta media hora. Claude está comprobado contra
    su `/usage`; Codex y Gemini siguen su código fuente, sin probar con cuenta.
  - Lleva liquid glass en vivo (hyprglass); sin el plugin es negra.
  - `qs ipc call usage demo` la enseña con datos de ejemplo.
  Debajo de la tira, un arquito blanco: al acercar el cursor se completa en
  un círculo suelto con el engrane; un clic abre Ajustes.

Hyprland deja libre lo que ocupa el marco: `gaps_out` se cuenta desde su borde
de adentro. Todas las medidas viven en `Theme.frame`; el trazo, en
`core/utils/FramePath.qml`.

## Impulso al interactuar

En un portátil, la shell sube la potencia un instante cuando la tocas (un
atajo, la barra, un cajón, el buscador) y la devuelve sola. En "Automático" el
procesador descansa entre tareas y tarda en despertar; una shell es justo eso,
trabajos cortos y de golpe. Medido en una MacBook de 12" (con el turbo
encendido): Spotlight pinta su primer cuadro en 105 ms en vez de 170, y en 60
si ⌘ avisó antes, sin el calor de dejar "Alto rendimiento" fijo (40-42 °C
contra 81 °C).

- **Cómo:** retiene un momento el perfil `performance` de
  power-profiles-daemon y lo suelta. No cambia el modo que elegiste, no
  escribe en disco y, si la shell se muere, el demonio lo suelta solo. Lo hace
  un ayudante en C de 27 KB (`quickshell/data/power/boost-hold.c`) que la
  shell compila la primera vez, como `caps-caret`.
- **Se adelanta:** `SUPER` al presionarse avisa antes de que llegue la segunda
  tecla; el cursor sobre la barra o la isla, antes del clic.
- **Límites:** solo sobre "Automático"; nada en bajo consumo, con la batería
  en 20 % o menos sin cargador ni con la pantalla bloqueada. No arranca con el
  procesador a 70 °C o más (y si ya iba, se corta a 80 °C).
- **Presupuesto:** 5 s de reserva que se rellenan despacio. En uso seguido son
  como mucho 14 s del primer minuto y, a la larga, un 15 % del tiempo; en
  tandas de 3 s con 1 s de descanso.
- **Dónde:** solo en equipos con batería y power-profiles-daemon. En el
  escritorio, o con TLP, no se compila ni se arranca nada.
- Se enciende y apaga en **Ajustes › Apariencia**. Para verlo trabajar:
  `qs ipc call boost dump` (qué se pidió, qué se dio, por qué se negó y cuánto
  tardó). Las reglas y sus números están en `quickshell/domain/power/Boost.qml`.

## Suspensión en la MacBook 12"

Recién instalado Arch, la MacBook 12" (2017) se cuelga al suspender. Con
`./install.sh --mac-sleep` (lo hace también el instalador completo) se arregla:

- **Que despierte:** una regla de udev impide que el disco se quede sin
  corriente mientras duerme.
- **Que no se despierte sola:** con la tapa abierta, su sensor la despertaba a
  los pocos segundos. Un gancho de systemd-sleep lo apaga solo en ese caso.
- **Que vuelva rápido:** el kernel tardaba hasta 14 s en volver a encender los
  núcleos del procesador. El mismo gancho los apaga antes de dormir y los
  enciende al despertar, que es inmediato.

Dormida con la tapa cerrada despierta al abrirla; con la tapa abierta («Reposo»
en el menú), con el botón de encendido. Qué vio y qué hizo queda en
`journalctl -t dotfiles-lid-wake`. Los archivos están en `systemd/mac-sleep`.

## Carga optimizada

En **Ajustes › Batería › Salud de la batería (i)**: detiene la carga en 80 %.
Enchufada, el equipo funciona con el cargador y la batería solo ayuda en los
picos. **Cargar al 100 % esta vez** (ahí o en el menú de la batería) quita el
límite y lo devuelve solo al desenchufar, o tras dos horas llena.

Sale si Linux ofrece el límite en `/sys` (pide contraseña y sin "esta vez"). En
la MacBook 12" 2017 vive en el chip de Apple: `./install.sh --charge-limit`
instala `charge-limit.py` y su permiso; cómo quitarlo está en `install.sh`.

## Shaders

El liquid glass dibujado por la shell (sin hyprglass) usa shaders de
`quickshell/core/shaders/`. Quickshell no lee el `.frag`: lee el `.qsb`
compilado, y los dos van en el repo. Por eso **no hace falta nada para usarlos**,
y el compilador no está en `install.sh`.

Solo si cambias un `.frag` hay que volver a compilarlo (y subir el `.qsb`
nuevo). El compilador viene en `qt6-shadertools`:

```bash
sudo pacman -S qt6-shadertools
cd quickshell/core/shaders
/usr/lib/qt6/bin/qsb --qt6 -o liquidglass.frag.qsb liquidglass.frag      # los cajones
/usr/lib/qt6/bin/qsb --qt6 -o floatingglass.frag.qsb floatingglass.frag  # las notificaciones
```

Mover los números del vidrio (`Theme.glass`: cuánto negro, el ancho del canto,
cuánto dobla) no necesita compilar: son uniformes que el shader recibe al
correr.

## La shell por IPC

Lo que hacen los atajos también se puede llamar a mano. (Los atajos de
teclado ya no pasan por aquí: llegan directo de Hyprland con
`hl.dsp.global("quickshell:<nombre>")`, que es más rápido que arrancar
`qs ipc call`. Siguen por IPC el brillo, los medios, las capturas y el
bloqueo.)

```bash
qs ipc call launcher open|close|toggle
qs ipc call launcher mode apps      # apps, files o all
qs ipc call clipboard open|close|toggle
qs ipc call mission open|close|toggle
qs ipc call wallpaper open|close|toggle|next|previous
qs ipc call notifications open|close|toggle   # en el monitor enfocado
qs ipc call settings open|close|toggle
qs ipc call settings go wifi        # bluetooth, airpods, iphone, sound, about…
qs ipc call capture region|screen|color
qs ipc call brightness up|down      # un paso de 16, como macOS
qs ipc call media playPause|next|previous
qs ipc call shortcuts open|close|toggle   # la chuleta de atajos
qs ipc call taildrop send "<rutas, una por línea>"|cancel|toggle
qs ipc call lock lock|status        # bloquear (no hay unlock: solo con contraseña)
qs ipc call boost dump|on|off|retry # el impulso al interactuar: cuentas, encender, apagar
```

Las preferencias de la shell (`preferences.json`, `usage.json`) se guardan en
`~/.local/state/quickshell/by-shell/<id>/`, no en el repo.

## iPhone (BlueFerry)

`./install.sh --blueferry` clona BlueFerry, arma sus paquetes de Arch y los
instala. Después se empareja desde su app (`blueferry-quickshell`). Su servicio
arranca solo al iniciar sesión, y su paquete ya deja `bluetoothd` con
`-E -P hfp`: no hace falta tocar `bluetooth.service`. Volver a correr
`--blueferry` lo actualiza si su código cambió (los BlueFerry viejos dejan
`bluetoothd` solo con `-E`, y así las llamadas no llegan).

- **Notificaciones y SMS/iMessage**: llegan a la isla; los mensajes se pueden
  responder desde ahí. Los de WhatsApp no: llegan por ANCS, que no tiene dónde
  mandar texto.
- **Llamadas** (experimental): `./install.sh --calls` instala oFono del AUR,
  le da permiso a tu usuario, enlaza `blueferry/wireplumber/51-bluez-ofono.conf`
  y las enciende. `blueferry/install.sh --status` revisa cómo va.
  Con eso las llamadas normales suenan en la isla con **Contestar** y
  **Rechazar** (con el nombre que puso el iPhone, aunque BlueFerry solo sepa el
  número) y, contestadas, se quedan como en el iPhone: plegada, el teléfono
  verde y el tiempo; desplegada, audio, silenciar, más y colgar. La shell las
  sigue con `gdbus monitor` y `busctl` (vienen con glib2 y systemd). Las de
  WhatsApp y otras apps se contestan con los botones del iPhone, en el iPhone.

## AirPods (LibrePods)

`./install.sh --airpods` instala LibrePods del AUR (`librepods-rust-git`). No
hace falta abrirlo ni ponerlo en el autostart: la shell lo arranca minimizado
al iniciar, porque necesita ser ella quien hospede la bandeja (LibrePods se
cierra si al arrancar no hay bandeja).

Con tus AirPods conectados:

- **El sonido se pasa a ellos** al conectarlos, como en macOS (una vez por
  conexión: si luego eliges otra salida, se respeta). Esto no necesita
  LibrePods.
- **Centro de control › Bluetooth** (o **Sonido**): tocarlos abre su página,
  como en macOS: batería de cada AirPod y del estuche, control de ruido
  (Desactivado, Transparencia, Adaptativo, Cancelación) y detección de
  conversación.
- **Ajustes › AirPods** aparece arriba de todo mientras están conectados; en
  Ajustes › Bluetooth, la (i) junto a ellos lleva ahí.
- **Isla dinámica**: al conectarlos enseña su nombre y su batería, y al cambiar
  de modo (también apretando el tallo) el modo nuevo. Se ensancha lo que pida
  el texto.

La shell no habla con los AirPods directamente: lee y "pulsa" el menú de la
bandeja de LibrePods (`quickshell/data/airpods/`). Lo que la shell no cubre
(renombrarlos, volumen personalizado, habilitar el modo Desactivado, controles
del tallo) está en la ventana de LibrePods: Ajustes › AirPods › Abrir
LibrePods….

**Modo Apple.** `--airpods` te pregunta (por defecto, no) si tu PC se presenta
como un aparato de Apple: agrega `DeviceID = bluetooth:004C:0000:0000` a
`/etc/bluetooth/main.conf`, guarda una copia en `~/.dotfiles_backup/<fecha>/` y
reinicia Bluetooth. No cambia tu MAC. Los AirPods le dan entonces lo que solo le
dan a Apple; en Linux, hoy, eso es sobre todo estar conectados a la vez al
iPhone y a la PC. LibrePods lo marca "bajo tu propio riesgo" porque la PC se
presenta así ante todos tus aparatos. Para quitarlo, vuelve a correr
`./install.sh --airpods`. Su estado sale en Ajustes › AirPods.

Sin LibrePods los AirPods funcionan como audífonos normales, solo sin esas
opciones. Si usas la versión vieja (Qt, `librepods-git`), cambia
`--start-minimized` por `--hide` en `LibrePodsRepository.qml`.

## Teclados

La shell funciona con cualquier teclado: el Apple, uno Dell, un ROG Strix Scope,
el de una laptop. Lo propio de Apple solo aparece cuando hay uno conectado.

**Emparejar** (Bluetooth): **Ajustes › Bluetooth › Dispositivos cercanos ›
Conectar**. Si el teclado pide un código, sale una hoja con el código en
grande: se escribe **en ese teclado** y luego Retorno/Enter. No se ve nada
mientras lo escribes (el teclado todavía no está conectado), y eso es normal.
Quickshell no trae un "agente de emparejamiento" (la pieza que enseña ese
código), así que la shell trae el suyo: `quickshell/data/bluetooth/pair-agent.py`,
en Python con `python-gobject`. Vive lo que dura un emparejamiento y se cierra
solo. Le sirve igual a un teléfono (compara el número) o a una bocina vieja
(te pide su PIN, casi siempre 0000).

**Ajustes › Teclado**:

- **Tus teclados**: los que estén conectados, de cualquier marca, cada uno una
  vez (aunque el sistema lo vea en varias partes: letras, multimedia…). Las
  cámaras, los audífonos y los mouses gamer que se anuncian como "teclado" no
  salen.
- **Distribución por teclado**: cada uno la suya (Latinoamérica, España,
  Inglés, Inglés internacional con AltGr para ñ y acentos); sin elegir, la de
  `hosts/<equipo>.lua`. Se aplica al momento y se guarda en
  `hypr/hosts/keyboard.lua`, que es de cada máquina: el Dell de la oficina y el
  ROG de casa no se pisan. En un teclado Apple, España e Inglés usan la
  variante `mac`.
- **Teclado Apple** (solo con uno conectado):
  - **F1–F12 como teclas estándar** y las teclas **° y <** de los teclados
    ISO: son opciones del driver `hid_apple` del kernel. Piden tu contraseña
    (pkexec) y se escriben en `/sys/module/hid_apple/parameters` y en
    `/etc/modprobe.d/hid_apple.conf`, sin tocar otras opciones de esa línea.
  - **Intercambiar ⌘ y ⌥**: no va en el driver sino en xkb, solo para el
    teclado Apple (`altwin:swap_lalt_lwin` en `hypr/hosts/keyboard.lua`): la ⌥
    izquierda hace de SUPER y la ⌘ de Alt, y la ⌥ derecha sigue siendo AltGr.
    No pide contraseña y se aplica solo a cualquier teclado Apple que
    conectes, también por cable.
  - **La fila de arriba**: qué hace cada tecla (ver Atajos).

  El driver de Apple solo maneja aparatos con el número de fabricante de
  Apple: el Dell y el ROG ni pasan por él. Algunos genéricos sí (los de chip
  SONiX, un Keychron en modo Mac…), porque se presentan como Apple; la shell
  los reconoce con la misma lista del kernel y no los trata como Apple. Por
  eso ⌘ y ⌥ van por xkb (en el driver se cambiarían también en ellos), y si
  hay uno conectado, la opción de ° y < lo advierte.

La lista de teclados se pone al día sola al conectar o desconectar uno, por
cable o Bluetooth: el kernel avisa y la shell lo escucha con `udevadm monitor`.

**Isla**: al conectar un teclado Bluetooth (de cualquier marca), su nombre y su
batería; al bajar de 20 % y de 10 %, el aviso en rojo. La batería la lee UPower
(los teclados la mandan por HID, no por BlueZ).

En el arranque dual: el menú de GRUB no ve teclados Bluetooth (para elegir
Windows, conéctalo con cable), y si lo emparejas en Windows y en Linux en la
misma PC, solo funciona en el último donde lo emparejaste: cada sistema guarda
su propia llave.

## Pantalla de bloqueo

La shell es el bloqueador de la sesión, en lugar de hyprlock
(`quickshell/modules/lock`). Se bloquea con `CTRL + SUPER + Q`, `SUPER + L` o
«Bloquear pantalla» en el menú de Arch, y sola:

- **Antes de dormirse** (cerrar la tapa, Suspender, el botón de encendido): la
  shell le pide a logind que la espere antes de suspender (un inhibidor de
  retraso, como hypridle), bloquea, y en cuanto Hyprland confirma que todo
  quedó tapado, lo deja dormir. Al abrir la tapa ya está bloqueada
  (`quickshell/data/session/SleepRepository.qml`). Lo ves con
  `systemd-inhibit --list`: «Tu shell … delay».
- **Al cerrar la tapa aunque no suspenda** (logind configurado para ignorar la
  tapa): el bind `switch:on:Lid Switch` de `keybindings.lua`.
- **Con `loginctl lock-session`**.

- **Cómo es segura**: usa el mismo protocolo de Wayland que hyprlock
  (ext-session-lock). El bloqueo lo sostiene Hyprland, no la shell: mientras
  dura, Hyprland no enseña nada más. La contraseña la revisa PAM
  (`quickshell/data/session/pam/lockscreen`, solo `pam_unix`); la shell nunca
  la compara.
- **Si la shell se cae bloqueada**: Hyprland deja los monitores de un color
  sólido (tu sesión no queda expuesta). Al volver a abrir la shell, se vuelve a
  bloquear sola (una marca en `$XDG_RUNTIME_DIR/z0-shell-locked`) y entras con
  tu contraseña. Para eso Hyprland necesita `misc.allow_session_lock_restore`
  (ya está en `look_feel.lua`). Para abrirla desde otra terminal (`CTRL + ALT +
  F3`, entras con tu usuario): `hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("qs")'`,
  y vuelves con `CTRL + ALT + F1` (o la que use tu sesión).
- **Probar el diseño sin bloquear nada**: `qs -p ~/.config/quickshell/lock-preview.qml`
  la abre en una ventana normal, con PAM de verdad.

## Pendiente

- **Pantalla de bloqueo**: bloquear sola por inactividad (`IdleMonitor` de
  Quickshell); huella (`pam_fprintd`);
  la música y las notificaciones en la pantalla; botones de apagar y
  reiniciar; que `update.sh` no reinicie la shell con la pantalla bloqueada.
- **Spotlight**: calculadora y secciones de Ajustes como resultados.
- **Portapapeles**: arrastrar una entrada del panel a otra app (macOS deja).
  Los archivos copiados en Nautilus vuelven a pegarse como texto (su ruta),
  no como archivos.
- **Liquid Glass**: el Centro de control, el portapapeles y las notificaciones
  lo tienen. Con el plugin hyprglass lo dibuja el compositor en vivo
  (`domain/desktop/Glass`); sin él, la shell lo pinta con un shader sobre una
  foto de la pantalla tomada al abrir (átomos `LiquidGlass` y
  `FloatingSurface`; ver [Shaders](#shaders)). Falta llevarlo a los demás
  cajones.
