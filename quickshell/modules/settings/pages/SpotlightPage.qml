// Ajustes › Spotlight: qué busca la búsqueda general, con qué buscador va a
// la web, el portapapeles (su panel es aparte, pero se configura aquí, junto
// a Spotlight: si guarda historial, qué hace al elegir y cuánto recuerda),
// el historial con el que se ordenan las apps, y los atajos (solo
// informativos: viven en tu config de Hyprland y en el propio panel).

import QtQuick
import qs.core.theme
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.clipboard
import qs.domain.launcher

SettingsPage {
    id: root

    readonly property var engineOptions: WebSearch.engines.map(engine => ({
        value: engine.id, label: engine.label
    }))

    SettingsHero {
        icon: Theme.systemIcons.search
        tint: Theme.window.tiles.gray
        title: "Spotlight"
        description: "Busca apps, archivos y la web desde el teclado. El portapapeles tiene su propio panel, en la esquina."
    }

    SettingsGroup {
        header: "Búsqueda general"
        footer: SearchFiles.available
            ? "Los archivos salen de plocate, que tiene su propio índice y lo actualiza una vez al día."
            : "plocate no está instalado: los archivos no aparecen. Instálalo con ./install.sh."

        ToggleRow {
            title: "Incluir archivos"
            subtitle: "Al buscar con Super + Espacio. El modo Archivos los busca siempre."
            enabled: SearchFiles.available
            checked: SearchFiles.inGeneral
            onToggled: SearchFiles.setInGeneral(!SearchFiles.inGeneral)
        }

        ToggleRow {
            title: "Incluir el portapapeles"
            subtitle: "Lo que copiaste y coincide, en su propia sección."
            enabled: SearchClipboard.available
            checked: SearchClipboard.inSpotlight
            onToggled: SearchClipboard.setInSpotlight(!SearchClipboard.inSpotlight)
        }

        SettingsRow {
            title: "Buscar en la web con"

            SegmentedControl {
                options: root.engineOptions
                current: WebSearch.engine.id
                onSelected: value => WebSearch.setEngine(value)
            }
        }
    }

    SettingsGroup {
        header: "Portapapeles"
        footer: "Se abre con Super + Shift + V (o Super + 3 desde Spotlight). Doble clic o Enter "
                + "pega; Ctrl + Enter y el botón de cada fila solo copian; el clic derecho tiene "
                + "lo demás. Las contraseñas de tu gestor no se guardan nunca."

        ToggleRow {
            title: "Historial del portapapeles"
            subtitle: SearchClipboard.recording
                ? "Guarda lo que copias para volver a usarlo."
                : "En pausa: lo que copies no se guarda. Lo que ya estaba se queda."
            enabled: SearchClipboard.available
            checked: SearchClipboard.recording
            onToggled: SearchClipboard.setRecording(!SearchClipboard.recording)
        }

        ToggleRow {
            title: "Pegar al elegir"
            subtitle: "Lo pega en la ventana donde estabas, como Win + V. Desactivado, solo lo copia."
            enabled: SearchClipboard.available
            checked: SearchClipboard.pastes
            onToggled: SearchClipboard.setPastes(!SearchClipboard.pastes)
        }

        SettingsRow {
            title: "Olvidar después de"
            subtitle: "Solo lo copiado con la hora apuntada; lo de antes se queda hasta que lo borres."

            PopupButton {
                enabled: SearchClipboard.available
                options: SearchClipboard.forgetOptions
                current: SearchClipboard.forgetAfter
                onSelected: value => SearchClipboard.setForgetAfter(value)
            }
        }
    }

    SettingsGroup {
        header: "Historial"
        footer: "Spotlight cuenta cuántas veces abres cada app para ponerte primero las "
                + "que más usas. Se guarda solo en este equipo."

        ToggleRow {
            title: "Recordar las apps que abro"
            checked: LaunchHistory.enabled
            onToggled: LaunchHistory.setEnabled(!LaunchHistory.enabled)
        }

        SettingsRow {
            glyph: Theme.systemIcons.history
            title: "Apps en el historial"
            value: String(LaunchHistory.appCount)

            PushButton {
                text: "Borrar historial"
                destructive: true
                enabled: LaunchHistory.appCount > 0
                onClicked: LaunchHistory.clear()
            }
        }
    }

    SettingsGroup {
        header: "Atajos"
        footer: "Los de Super + Espacio, Super + Shift + V y Super + , se cambian en "
                + "hypr/theme/config/keybindings.lua. Los demás funcionan con Spotlight abierto."

        SettingsRow {
            title: "Abrir Spotlight"
            value: "Super + Espacio"
        }

        SettingsRow {
            title: "Abrir el portapapeles"
            value: "Super + Shift + V"
        }

        SettingsRow {
            title: "Aplicaciones · Archivos · Portapapeles"
            value: "Super + 1 · 2 · 3"
        }

        SettingsRow {
            title: "Cambiar de modo"
            value: "Tab"
        }

        SettingsRow {
            title: "Abrir otra ventana · Mostrar en carpeta"
            value: "Ctrl + Enter"
        }

        SettingsRow {
            title: "Solo copiar (en el portapapeles)"
            value: "Ctrl + Enter"
        }

        SettingsRow {
            title: "Abrir Ajustes"
            value: "Super + ,"
        }
    }
}
