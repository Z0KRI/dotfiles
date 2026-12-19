pragma ComponentBehavior: Bound

// Ajustes › General › Idioma y región, como en macOS:
//   - Idiomas preferidos, en orden (el primero es el principal), con ↑ para
//     subir uno, − para quitarlo y "Agregar idioma…";
//   - Región (formatos de fecha, números y moneda), primer día de la semana
//     y el sistema de medidas que le toca;
//   - una vista previa de cómo se verán las fechas y los números;
//   - el aviso de cerrar sesión cuando lo guardado no es lo que usan las
//     apps abiertas.
//
// Las hojas (agregar idioma, elegir región, ¿cerrar sesión?) las pone la
// ventana de Ajustes. Las reglas son de LanguageRegion.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system
import qs.domain.time

SettingsPage {
    id: root

    Component.onCompleted: LanguageRegion.refresh()

    readonly property var preview: LanguageRegion.previewLocale

    // ── Si algo salió mal, arriba de todo ────────────────────
    SettingsGroup {
        visible: LanguageRegion.lastError !== ""

        SettingsRow {
            icon: Theme.systemIcons.warning
            tint: Theme.window.tiles.red
            title: "No se pudo cambiar"
            subtitle: LanguageRegion.lastError
        }
    }

    // ── Idiomas ──────────────────────────────────────────────
    SettingsGroup {
        header: "Idiomas preferidos"
        footer: "Las apps y los sitios web usan el primer idioma de esta lista que tengan. "
                + "La shell sigue en español."

        Repeater {
            model: LanguageRegion.preferred

            SettingsRow {
                id: language

                required property string modelData
                required property int index

                readonly property string spanish: LanguageRegion.spanishName(language.modelData)

                title: LanguageRegion.nativeName(language.modelData)
                subtitle: language.index === 0
                          ? "Principal" + (language.spanish !== language.title ? " · " + language.spanish : "")
                          : (language.spanish !== language.title ? language.spanish : "")

                Row {
                    spacing: root.ui.px(8)

                    CircleButton {
                        visible: language.index > 0
                        enabled: !LanguageRegion.applying
                        icon: Theme.systemIcons.arrowUp
                        onClicked: LanguageRegion.moveUp(language.modelData)
                    }

                    CircleButton {
                        visible: LanguageRegion.preferred.length > 1
                        enabled: !LanguageRegion.applying
                        icon: Theme.systemIcons.minus
                        onClicked: LanguageRegion.removeLanguage(language.modelData)
                    }
                }
            }
        }

        SettingsRow {
            title: LanguageRegion.applying ? "Aplicando… (si te pide tu contraseña, escríbela)" : "Agregar un idioma"

            Spinner {
                visible: LanguageRegion.applying
                size: root.ui.px(15)
                color: Theme.window.textMuted
            }

            PushButton {
                enabled: !LanguageRegion.applying
                text: "Agregar…"
                onClicked: LanguageRegion.openAddLanguage()
            }
        }
    }

    // ── El aviso ─────────────────────────────────────────────
    SettingsGroup {
        visible: LanguageRegion.needsLogout && !LanguageRegion.applying

        SettingsRow {
            icon: Theme.systemIcons.warning
            tint: Theme.window.tiles.orange
            title: "Cierra sesión para aplicar los cambios"
            subtitle: "Las apps leen el idioma y la región al abrirse, y la sesión al iniciar."

            PushButton {
                text: "Cerrar sesión…"
                onClicked: LanguageRegion.askLogout()
            }
        }
    }

    // ── Región y formatos ────────────────────────────────────
    SettingsGroup {
        SettingsRow {
            title: "Región"
            subtitle: "Formato de fechas, horas, números, moneda, medidas y papel"
            value: LanguageRegion.regionName

            PushButton {
                enabled: !LanguageRegion.applying
                text: "Cambiar…"
                onClicked: LanguageRegion.openRegions()
            }
        }

        SettingsRow {
            title: "Primer día de la semana"
            subtitle: "En los calendarios de la shell"

            PopupButton {
                options: LanguageRegion.firstDayOptions
                current: LanguageRegion.firstDayPref
                onSelected: value => LanguageRegion.setFirstDay(value)
            }
        }

        SettingsRow {
            title: "Sistema de medidas"
            value: root.preview.measurementSystem === Locale.MetricSystem ? "Métrico"
                 : root.preview.measurementSystem === Locale.ImperialUSSystem ? "Estados Unidos"
                 : "Reino Unido"
        }
    }

    // ── Vista previa ─────────────────────────────────────────
    Rectangle {
        width: parent.width
        height: samples.implicitHeight + root.ui.px(28)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Column {
            id: samples

            x: root.ui.px(14)
            y: root.ui.px(14)
            width: parent.width - root.ui.px(28)
            spacing: root.ui.px(6)

            Label {
                text: "Así se verán en tus apps"
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontCaption
                font.weight: Font.DemiBold
            }

            Label {
                width: parent.width
                text: Clock.now.toLocaleDateString(root.preview, Locale.LongFormat)
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
                elide: Text.ElideRight
            }

            Label {
                width: parent.width
                text: Clock.now.toLocaleString(root.preview, Locale.ShortFormat)
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
            }

            Label {
                width: parent.width
                text: Number(1234567.89).toLocaleString(root.preview, "f", 2)
                      + "     " + Number(4567.89).toLocaleCurrencyString(root.preview)
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontBody
            }
        }
    }
}
