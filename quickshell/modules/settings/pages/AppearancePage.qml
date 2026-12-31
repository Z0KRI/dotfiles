pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Ajustes › Apariencia: modo, color de acento, fondo de pantalla y el
// tamaño de la shell.
//
// Y Liquid Glass: el vidrio de la shell (barra, isla, cajones), encendido o
// apagado. Apagado, los paneles van en negro entero: lo más ligero para la
// gráfica (./install.sh lo deja así en equipos modestos), y la barra lateral
// de Ajustes queda mate (opaca) en vez de vidrio (Theme.glassAlpha).
//
// Y el impulso al interactuar (domain/power/Boost): más potencia un instante
// cuando tocas la shell. Solo sale en un equipo con batería.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.desktop
import qs.domain.power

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

    SettingsGroup {
        footer: !Glass.enabled
            ? "Los paneles de la shell van en negro y Ajustes en mate: lo más ligero para la gráfica."
            : Glass.live
                ? "El vidrio se dibuja en vivo y usa la gráfica mientras algo se mueve. "
                  + "Si la shell se siente lenta en este equipo, apágalo."
                : "Sin el plugin hyprglass, el vidrio es una foto de la pantalla que no se mueve. "
                  + "Para tenerlo en vivo: ./install.sh --glass"

        ToggleRow {
            title: "Liquid Glass"
            subtitle: "El vidrio de la barra, la isla y los cajones."
            checked: Glass.enabled
            onToggled: Glass.setEnabled(!Glass.enabled)
        }
    }

    // El impulso al interactuar. En un equipo sin batería no existe, y el
    // grupo no sale. El pie dice qué falta si este equipo no puede, o cuándo
    // NO se usa: lo que le importa a quien cuida la batería.
    SettingsGroup {
        visible: Boost.supported

        readonly property var missingText: ({
            daemon: "Necesita power-profiles-daemon: corre ./install.sh. Si usas TLP o auto-cpufreq, "
                    + "ellos ya manejan la energía y install.sh no lo instala.",
            profile: "Este equipo no tiene modo de alto rendimiento: no hay de dónde sacar el impulso.",
            compiler: "No se pudo compilar su ayudante (falta base-devel). ./install.sh --check dice qué falta.",
            sensor: "No encuentro el sensor de temperatura del procesador, y sin él no se impulsa.",
            crash: "Su ayudante no arranca. Para reintentarlo: qs ipc call boost retry"
        })

        footer: !Boost.available
            ? (missingText[Boost.missing] ?? "")
            : Boost.enabled
                ? "Sube la potencia un instante cuando abres, cierras o buscas algo, y la devuelve sola. "
                  + "No se usa en bajo consumo, con la batería en 20 % o menos sin cargador ni con el "
                  + "procesador caliente. Tiene un presupuesto: a la larga, un 15 % del tiempo."
                : "Apagado, la shell responde con la potencia del modo de energía que tengas."

        ToggleRow {
            title: "Impulso al interactuar"
            subtitle: "Más potencia un instante al usar la shell."
            enabled: Boost.available
            checked: Boost.enabled && Boost.available
            onToggled: Boost.setEnabled(!Boost.enabled)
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
