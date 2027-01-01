//@ pragma DropExpensiveFonts
//@ pragma Env QSG_NO_DEPTH_BUFFER=1
//@ pragma Env QSG_NO_STENCIL_BUFFER=1
//@ pragma Env QSG_ATLAS_WIDTH=1024
//@ pragma Env QSG_ATLAS_HEIGHT=1024

// Pragmas (van antes de cualquier import):
//   DropExpensiveFonts  fontconfig ignora las fuentes .woff/.woff2, que se
//                       descomprimen en memoria. Tus fuentes son .ttf.
//   QSG_NO_DEPTH_BUFFER, QSG_NO_STENCIL_BUFFER
//                       Qt reserva por ventana una memoria de profundidad y
//                       de recorte que aquí no hace falta: unos 100 MB por
//                       cada una a pantalla completa (a 2304x1440), y hay
//                       cuatro siempre vivas. A cambio, NO funciona recortar
//                       (`clip: true`) algo GIRADO, él o quien lo contiene:
//                       se saldría de su caja. Los recortes rectos, los
//                       redondos (ClippingRectangle) y las Shape sí.
//   QSG_ATLAS_WIDTH, QSG_ATLAS_HEIGHT
//                       Qt junta las imágenes chicas de cada ventana (íconos,
//                       carátulas) en una sola textura, y la dimensiona según
//                       la ventana: 4096x2048 (32 MB) en una a pantalla
//                       completa, reservada entera al pintar la primera. Con
//                       1024x1024 son 4 MB; las imágenes de más de 511 px, o
//                       las que ya no quepan, van en su propia textura.
//   UseQApplication     NO está a propósito: solo lo necesitan los menús
//                       nativos de la bandeja. La bandeja sí se usa (para
//                       LibrePods), pero su menú se lee desde QML, sin abrirlo.
//                       Sin él Quickshell usa QGuiApplication y no levanta la
//                       parte de widgets.

// La raíz de tu shell. Cada feature vive en modules/ y se declara aquí una
// sola vez. Las que se manejan desde fuera abren su puerta por IPC:
//   qs ipc call launcher open|close|toggle
//   qs ipc call clipboard open|close|toggle
//   qs ipc call mission   open|close|toggle
//   qs ipc call wallpaper open|close|toggle|next|previous
//   qs ipc call notifications open|close|toggle
//   qs ipc call settings open|close|toggle|go <sección>
//   qs ipc call capture  region|screen|color
//   qs ipc call brightness up|down
//   qs ipc call media    playPause|next|previous
//   qs ipc call shortcuts open|close|toggle
//   qs ipc call taildrop send "<rutas, una por línea>"|cancel|toggle
//   qs ipc call lock     lock|status
//   qs ipc call boost    dump|on|off|retry
//
// Los atajos que abren algo (Spotlight, portapapeles, Mission Control,
// Ajustes, la chuleta) ya no pasan por ahí: llegan directo de Hyprland
// (GlobalShortcut en cada módulo, hl.dsp.global en keybindings.lua), sin
// arrancar `qs ipc call`. Brillo, medios, capturas y bloqueo siguen por IPC.
// Para lo demás, el IPC queda para scripts y la terminal.

import QtQuick
import Quickshell
import qs.modules.bar
import qs.modules.launcher
import qs.modules.clipboard
import qs.modules.mission
import qs.modules.wallpaper
import qs.modules.island
import qs.modules.settings
import qs.modules.capture
import qs.modules.keys
import qs.modules.shortcuts
import qs.modules.polkit
import qs.modules.lock
import qs.modules.resize
import qs.modules.usage
import qs.modules.caps

ShellRoot {
    // El fondo primero: es lo de más abajo.
    Wallpaper {}
    // Las esquinas de las ventanas flotantes, para redimensionarlas. Su capa
    // se crea solo cuando hay flotantes; que el marco y sus pestañas queden
    // encima lo fija una regla de Hyprland (workspace_windows_rules.lua).
    WindowResize {}

    // El uso de los CLI de IA: una tira de anillos en el borde derecho.
    UsageStrip {}

    // El indicador de Bloq Mayús, como en macOS Sonoma.
    CapsIndicator {}
    Bar {}
    Island {}
    Launcher {}
    Clipboard {}
    Mission {}
    Settings {}
    Capture {}
    Shortcuts {}
    MediaKeys {}
    // El impulso al interactuar: ⌘ al presionarse y su diagnóstico.
    BoostKeys {}
    // La ventana de la contraseña: la shell es tu agente de polkit.
    Polkit {}
    // La pantalla de bloqueo: la shell es el bloqueador (en lugar de hyprlock).
    Lock {}
}
