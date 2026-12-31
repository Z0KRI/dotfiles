// La feature de Ajustes. Siempre viva, pero la ventana solo existe mientras
// está abierta (LazyLoader), igual que tu launcher.
//
// El atajo (SUPER + ,) llega directo de Hyprland, por el GlobalShortcut
// `settings`. El IPC queda para el .desktop, scripts y la terminal:
//   qs ipc call settings toggle
//   qs ipc call settings open
//   qs ipc call settings go wifi
//   qs ipc call settings close

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.domain.desktop
import qs.domain.input
import qs.domain.keyboard
import qs.domain.power
import qs.domain.settings
import qs.domain.system
import qs.domain.time

Scope {
    id: root

    // El atajo de teclado llega por aquí, directo de Hyprland (hl.dsp.global
    // en hypr/), sin arrancar `qs ipc call`. El IPC de abajo sigue para
    // scripts y la terminal.
    GlobalShortcut {
        name: "settings"
        description: "Ajustes del Sistema"
        onPressed: SettingsControl.toggle()
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            SettingsControl.toggle();
        }

        function open(): void {
            SettingsControl.open("");
        }

        function go(section: string): void {
            SettingsControl.open(section);
        }

        function close(): void {
            SettingsControl.close();
        }
    }

    // Despierta al arrancar los dominios que APLICAN una preferencia guardada
    // (modo oscuro, acento y tamaño; brillo; luz nocturna). Un singleton se
    // crea la primera vez que alguien lo toca: si nadie los tocara hasta abrir
    // Ajustes, tu luz nocturna no volvería sola después de reiniciar.
    //
    // AppleKeyboard por lo mismo: le pone ⌘ y ⌥ cambiadas a un teclado Apple
    // que conectes por primera vez (o por cable), aunque Ajustes no se abra.
    //
    // SoftwareUpdate: busca actualizaciones de tus dotfiles sola, y tras un
    // update reabre Ajustes para enseñarte cómo salió.
    //
    // BatteryHealth: anota el historial de la batería cada minuto (las
    // gráficas de Ajustes › Batería) y aplica el modo de bajo consumo al
    // conectar o quitar el cargador.
    //
    // DateTime: la zona horaria automática (si la encendiste) se revisa al
    // arrancar y cada 2 horas.
    //
    // Autocorrect: corrige al escribir desde que arranca la shell.
    //
    // Boost: el impulso al interactuar mira qué se abre desde el arranque.
    readonly property var awake: [Appearance.dark, Brightness.value, NightLight.enabled,
                                  AppleKeyboard.swapCommandOption, SoftwareUpdate.available,
                                  BatteryHealth.recording, DateTime.autoZone,
                                  Autocorrect.enabled, Boost.enabled]

    LazyLoader {
        active: SettingsControl.shown

        component: SettingsWindow {}
    }
}
