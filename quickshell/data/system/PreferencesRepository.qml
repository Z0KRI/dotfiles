// REPOSITORIO: todas las preferencias de tu shell que sobreviven a
// reinicios. Las usan el Centro de control y Ajustes. Se guardan en JSON,
// igual que el historial del launcher.
//
// Dos cosas que conviene saber:
//
// 1. Una clave que no está en el archivo conserva su valor por defecto. Por
//    eso agregar una preferencia nueva no rompe tu preferences.json viejo:
//    la primera vez que cambies algo, se escribe con todas las claves.
// 2. Se guarda con un pequeño retraso (debounce). Un deslizador manda decenas
//    de cambios por segundo; sin esto, cada pixel sería una escritura a disco.
//    Mientras haya un guardado pendiente no se recarga el archivo: si no, la
//    versión vieja del disco pisaría lo que acabas de mover.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // ── Apariencia ──────────────────────────────────────────
    property alias dark: adapter.dark
    property alias autoAppearance: adapter.autoAppearance
    property alias accent: adapter.accent
    property alias shellSize: adapter.shellSize
    // El impulso al interactuar (domain/power/Boost).
    property alias interactionBoost: adapter.interactionBoost
    // "Reposo" sin suspender (domain/session/SessionActions).
    property alias sleepWithoutSuspend: adapter.sleepWithoutSuspend

    // ── Fondo de pantalla ───────────────────────────────────
    // La ruta del elegido. Si deja de estar en la carpeta, se usa el primero.
    property alias wallpaper: adapter.wallpaper

    // ── Pantallas ───────────────────────────────────────────
    property alias brightness: adapter.brightness
    property alias nightLight: adapter.nightLight
    property alias nightTemperature: adapter.nightTemperature

    // ── Notificaciones ──────────────────────────────────────
    property alias doNotDisturb: adapter.doNotDisturb
    property alias dndAllowCalls: adapter.dndAllowCalls
    property alias notificationBanners: adapter.notificationBanners
    property alias notificationDedupe: adapter.notificationDedupe
    property alias notificationApps: adapter.notificationApps

    // ── Barra de menús ──────────────────────────────────────
    property alias barAutoHide: adapter.barAutoHide
    property alias barPinnedWorkspaces: adapter.barPinnedWorkspaces
    property alias barShowActiveApp: adapter.barShowActiveApp
    property alias barShowBattery: adapter.barShowBattery
    property alias lowPowerMode: adapter.lowPowerMode
    property alias barShowBatteryPercent: adapter.barShowBatteryPercent
    property alias barShowWifi: adapter.barShowWifi
    property alias barShowAirPods: adapter.barShowAirPods
    property alias barShowSpotlight: adapter.barShowSpotlight
    property alias barShowClock: adapter.barShowClock
    property alias barShowNotifications: adapter.barShowNotifications
    property alias clockShowDate: adapter.clockShowDate
    property alias clock24h: adapter.clock24h

    // ── Fecha y hora · Idioma y región ──────────────────────
    property alias timezoneAuto: adapter.timezoneAuto
    property alias firstDayOfWeek: adapter.firstDayOfWeek

    // ── Isla ────────────────────────────────────────────────
    property alias islandVolume: adapter.islandVolume
    property alias islandPlayer: adapter.islandPlayer
    property alias islandAirPods: adapter.islandAirPods
    property alias islandKeyboard: adapter.islandKeyboard
    property alias islandPhone: adapter.islandPhone
    property alias islandBrightness: adapter.islandBrightness
    property alias islandBattery: adapter.islandBattery
    property alias islandExpandOnHover: adapter.islandExpandOnHover
    // El reproductor desplegado enseña la letra (en vez de los controles).
    property alias islandLyrics: adapter.islandLyrics

    // ── Teclado ─────────────────────────────────────────────
    property alias keyboardSwapCommand: adapter.keyboardSwapCommand
    property alias autocorrect: adapter.autocorrect
    property alias autocorrectLearned: adapter.autocorrectLearned

    // ── Spotlight ───────────────────────────────────────────
    property alias launcherHistory: adapter.launcherHistory
    property alias launcherSearchEngine: adapter.launcherSearchEngine
    property alias launcherFiles: adapter.launcherFiles
    property alias launcherPaste: adapter.launcherPaste
    property alias launcherClipboard: adapter.launcherClipboard
    property alias clipboardForgetHours: adapter.clipboardForgetHours

    // ── Actualización de software ───────────────────────────
    property alias updateAutoCheck: adapter.updateAutoCheck
    property alias updateSeenAt: adapter.updateSeenAt
    property alias updateTonightAt: adapter.updateTonightAt

    FileView {
        id: file

        path: Quickshell.statePath("preferences.json")
        watchChanges: true

        onFileChanged: {
            if (!saveTimer.running)
                reload();
        }

        onAdapterUpdated: saveTimer.restart()

        // La primera vez el archivo no existe: se crea con los valores por defecto.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: adapter

            property bool dark: false
            property bool autoAppearance: false
            property string accent: "blue"
            // El tamaño de la shell: "auto" (según cada pantalla) o un breakpoint
            // ("xl", "2xl", "3xl", "4xl"). Ajustes › Apariencia › Tamaño.
            property string shellSize: "auto"
            // Impulso al interactuar: subir la potencia un instante al abrir,
            // cerrar o buscar. Ajustes › Apariencia. Solo hace algo en un
            // equipo con batería y power-profiles-daemon.
            property bool interactionBoost: false
            // "Reposo" bloquea y apaga la pantalla en vez de suspender. Para
            // los equipos que no despiertan de la suspensión. Ajustes › Batería.
            property bool sleepWithoutSuspend: false
            property string wallpaper: ""       // ruta del fondo elegido

            property real brightness: 1.0
            property bool nightLight: false
            property int nightTemperature: 4000 // kelvin

            property bool doNotDisturb: false
            property bool dndAllowCalls: true
            property bool notificationBanners: true
            property bool notificationDedupe: true

            // Una entrada por app que te ha notificado:
            // { name: "WhatsApp", phone: true, allowed: true }
            property var notificationApps: []

            property string barAutoHide: "fullscreen" // always | fullscreen | never
            property var barPinnedWorkspaces: [1]
            property bool barShowActiveApp: true
            property bool barShowBattery: true         // el ícono de batería (si hay)
            // Modo de bajo consumo: "never", "always", "battery" (solo con la
            // batería) o "adapter" (solo con el cargador). Ajustes › Batería.
            property string lowPowerMode: "never"
            property bool barShowBatteryPercent: true
            property bool barShowAirPods: true          // los AirPods, mientras están conectados
            property bool barShowWifi: true             // el ícono de red (cable o Wi-Fi)
            property bool barShowSpotlight: true        // la lupa de Spotlight
            property bool barShowClock: true            // la fecha y la hora
            property bool barShowNotifications: true     // la campana
            property bool clockShowDate: true
            property bool clock24h: false
            // Zona horaria según tu ubicación (por IP). Ajustes › Fecha y hora.
            property bool timezoneAuto: false
            // El primer día de la semana en los calendarios de la shell: -1 =
            // el de tu región; 0 = domingo, 1 = lunes… Ajustes › Idioma y región.
            property int firstDayOfWeek: -1

            property bool islandVolume: true
            property bool islandPlayer: true
            property bool islandAirPods: true
            property bool islandKeyboard: true
            property bool islandPhone: true
            property bool islandBrightness: true
            property bool islandBattery: true
            property bool islandExpandOnHover: true
            property bool islandLyrics: false

            // ⌘ y ⌥ cambiadas en los teclados Apple (domain/keyboard/AppleKeyboard).
            property bool keyboardSwapCommand: false
            // Corregir la ortografía al escribir (domain/input/Autocorrect) y
            // las palabras cuya corrección rechazaste, en minúsculas.
            property bool autocorrect: true
            property var autocorrectLearned: []

            property bool launcherHistory: true
            property string launcherSearchEngine: "google" // google | duckduckgo | bing
            property bool launcherFiles: true    // archivos en la búsqueda general
            property bool launcherPaste: true    // el portapapeles pega, no solo copia
            property bool launcherClipboard: true  // el portapapeles en la búsqueda general
            // Horas que se guarda lo copiado (8, 24, 168); 0 = para siempre.
            // "Nunca" por defecto: borrar historial sin que lo pidas no.
            property int clipboardForgetHours: 0

            property bool updateAutoCheck: true  // buscar actualizaciones de los dotfiles solo
            // El `at` (hora unix) del último resultado de update.sh que ya te
            // enseñó Ajustes: para reabrirse una sola vez tras reiniciar la shell.
            property real updateSeenAt: 0
            // "Actualizar esta noche": desde qué hora (unix) se puede instalar.
            // 0 = no hay nada programado.
            property real updateTonightAt: 0
        }
    }

    Timer {
        id: saveTimer
        interval: 250
        onTriggered: file.writeAdapter()
    }
}