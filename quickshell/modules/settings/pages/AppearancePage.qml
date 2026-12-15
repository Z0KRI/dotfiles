pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Ajustes › Apariencia: modo, color de acento, fondo de pantalla y el
// tamaño de la shell.
//
// (Liquid Glass ya no se elige aquí: la barra lateral de Ajustes, que era lo
// único de vidrio, se quedó fija en Theme.glassTint.)

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.desktop

SettingsPage {
    id: root

    // El tamaño que Automático le da a la pantalla donde está Ajustes.
    readonly property string autoSize: Appearance.autoSizeFor(Screen.width)

    readonly property var accentNames: ({
        blue: "Azul", purple: "Morado", pink: "Rosa", red: "Rojo",
        orange: "Naranja", yellow: "Amarillo", green: "Verde", graphite: "Grafito"
    })

    SettingsGroup {
        footer: Appearance.mode === "auto"
            ? "Automático cambia a oscuro de 7 p.m. a 7 a.m."
            : ""

        SettingsRow {
            title: "Apariencia"
            implicitHeight: root.ui.px(96)

            Row {
                spacing: root.ui.px(6)

                AppearanceOption {
                    look: "light"
                    text: "Claro"
                    selected: Appearance.mode === "light"
                    onActivated: Appearance.setMode("light")
                }

                AppearanceOption {
                    look: "dark"
                    text: "Oscuro"
                    selected: Appearance.mode === "dark"
                    onActivated: Appearance.setMode("dark")
                }

                AppearanceOption {
                    look: "auto"
                    text: "Automático"
                    selected: Appearance.mode === "auto"
                    onActivated: Appearance.setMode("auto")
                }
            }
        }

        SettingsRow {
            title: "Color de acento"
            subtitle: root.accentNames[Appearance.accent] ?? ""

            Row {
                spacing: root.ui.px(4)

                Repeater {
                    model: Appearance.accentIds

                    ColorSwatch {
                        required property string modelData

                        tint: Theme.isDark
                            ? Theme.accents[modelData].dark
                            : Theme.accents[modelData].light
                        selected: Appearance.accent === modelData
                        onActivated: Appearance.setAccent(modelData)
                    }
                }
            }
        }
    }

    // El fondo: cuál está puesto y el botón al selector (el cajón de tarjetas
    // que sale del borde de abajo). Los fondos no se agregan aquí: son las
    // imágenes de la carpeta.
    SettingsGroup {
        header: "Fondo de pantalla"
        footer: "Se leen solos de " + Wallpapers.folder + ": lo que pongas o quites ahí "
                + "aparece o desaparece del selector, sin reiniciar nada."

        SettingsRow {
            glyph: Theme.systemIcons.launcher.image
            title: Wallpapers.current ? Wallpapers.current.name : "Ninguno"
            subtitle: Wallpapers.empty
                ? "La carpeta está vacía: se ve el fondo de Hyprland."
                : Wallpapers.list.length + (Wallpapers.list.length === 1 ? " fondo" : " fondos")

            Row {
                spacing: root.ui.px(6)

                PushButton {
                    text: "Abrir la carpeta"
                    onClicked: Wallpapers.openFolder()
                }

                PushButton {
                    primary: true
                    enabled: !Wallpapers.empty
                    text: "Elegir…"
                    onClicked: Wallpapers.open()
                }
            }
        }
    }

    // ── Tamaño de la shell ───────────────────────────────────
    //
    // Como "Tamaño" en Pantallas de macOS: ventanitas con "Aa", de más
    // espacio a más grande. Automático deja que cada pantalla use el suyo.
    // El cambio se ve al instante en toda la shell, Ajustes incluido.
    SettingsGroup {
        header: "Tamaño"
        footer: Appearance.size === "auto"
            ? "Cada pantalla usa el tamaño que va con su ancho; en esta, "
              + Appearance.sizeLabel(root.autoSize) + ". Elige uno para usarlo en todas."
            : "La barra, la isla, los menús y Ajustes se ven en " + Appearance.sizeLabel(Appearance.size)
              + " en todas tus pantallas."

        ToggleRow {
            title: "Automático"
            subtitle: "Según el ancho de cada pantalla."
            checked: Appearance.size === "auto"
            onToggled: Appearance.setSize(Appearance.size === "auto" ? root.autoSize : "auto")
        }

        Item {
            width: parent.width
            height: sizeOptions.height + root.ui.px(46)

            Row {
                id: sizeOptions

                anchors.horizontalCenter: parent.horizontalCenter
                y: root.ui.px(14)
                spacing: root.ui.px(10)

                Repeater {
                    model: Appearance.sizes

                    ScaleOption {
                        id: option

                        required property var modelData
                        required property int index

                        weight: option.index / Math.max(1, Appearance.sizes.length - 1)
                        text: option.modelData.label
                        // En Automático se marca el que le toca a esta pantalla.
                        selected: option.modelData.id === (Appearance.size === "auto"
                                                           ? root.autoSize : Appearance.size)
                        opacity: Appearance.size === "auto" && !option.selected ? 0.6 : 1
                        onActivated: Appearance.setSize(option.modelData.id)
                    }
                }
            }

            Label {
                anchors.left: sizeOptions.left
                anchors.top: sizeOptions.bottom
                anchors.topMargin: root.ui.px(6)
                text: "Más espacio"
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
            }

            Label {
                anchors.right: sizeOptions.right
                anchors.top: sizeOptions.bottom
                anchors.topMargin: root.ui.px(6)
                text: "Más grande"
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
            }
        }
    }
}
