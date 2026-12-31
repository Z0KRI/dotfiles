pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Ajustes › General › Actualización de software, como en macOS, pero para
// tus dotfiles. Una tarjeta por cosa:
//   - lo que pasa ahora: hay cambios (qué traen, "Actualizar esta noche",
//     "Actualizar ahora" y la ⓘ), instalando con su barra, al día, o por qué
//     no se puede;
//   - la versión instalada (solo si hay otra más nueva: si no, ya lo dice la
//     primera tarjeta);
//   - las actualizaciones automáticas, con su ⓘ;
//   - los paquetes que falten, con "Instalar", y el plugin del vidrio en
//     vivo (hyprglass), con su comando;
//   - de dónde viene todo, y el "?" de ayuda.
//
// La página solo pinta y avisa: qué se puede y qué no lo decide
// SoftwareUpdate. Las hojas las pone la ventana, y la contraseña la pide la
// shell (modules/polkit).

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system

SettingsPage {
    id: root

    // Al abrir se busca otra vez (si lo último tiene más de un minuto).
    Component.onCompleted: SoftwareUpdate.refresh()

    // Qué tarjeta va en medio. Una sola a la vez.
    readonly property string view: {
        if (SoftwareUpdate.busy)
            return "busy";
        if (SoftwareUpdate.error !== "")
            return "error";
        if (!SoftwareUpdate.loaded)
            return "checking";
        return SoftwareUpdate.available ? "available" : "current";
    }

    // La ruedita de "trabajando", del tamaño de una fila.
    component RowSpinner: Spinner {
        size: root.ui.px(15)
        color: Theme.window.textMuted
    }

    // ── Buscando por primera vez ─────────────────────────────
    SettingsGroup {
        visible: root.view === "checking"

        SettingsRow {
            title: "Buscando actualizaciones…"

            RowSpinner {}
        }
    }

    // ── No se puede buscar ───────────────────────────────────
    SettingsGroup {
        visible: root.view === "error"

        SettingsRow {
            glyph: Theme.systemIcons.warning
            title: "No se pueden buscar actualizaciones"
            subtitle: SoftwareUpdate.errorText
        }
    }

    // ── Instalando ───────────────────────────────────────────
    //
    // La misma tarjeta, con la barra en lugar del botón.
    SettingsGroup {
        visible: root.view === "busy"
        footer: "La shell se cierra y vuelve sola en unos segundos; tus ventanas no se tocan. "
                + "Al terminar, Ajustes se abre de nuevo aquí."

        Item {
            width: parent.width
            height: root.ui.px(60)

            SymbolTile {
                id: busyTile

                anchors.left: parent.left
                anchors.leftMargin: root.ui.px(12)
                anchors.verticalCenter: parent.verticalCenter
                size: root.ui.px(36)
                icon: Theme.systemIcons.softwareUpdate
                tint: Theme.window.tiles.blue
            }

            Column {
                anchors.left: busyTile.right
                anchors.leftMargin: root.ui.px(12)
                anchors.right: parent.right
                anchors.rightMargin: root.ui.px(14)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.ui.px(7)

                Label {
                    width: parent.width
                    text: SoftwareUpdate.busyText
                    color: Theme.window.text
                    font.pixelSize: root.ui.window.fontBody
                    elide: Text.ElideRight
                }

                ProgressBar {
                    width: parent.width
                    value: SoftwareUpdate.busyProgress
                }
            }
        }
    }

    // ── Hay cambios ──────────────────────────────────────────
    SettingsGroup {
        visible: root.view === "available"

        SettingsStatus {
            icon: Theme.systemIcons.softwareUpdate
            title: "Dotfiles " + SoftwareUpdate.latest
            subtitle: SoftwareUpdate.plural(SoftwareUpdate.behind, "cambio", "cambios")
                      + (SoftwareUpdate.commits.length > 0
                         ? " — " + SoftwareUpdate.ago(SoftwareUpdate.commits[0].date) : "")

            PushButton {
                visible: !SoftwareUpdate.tonight
                enabled: SoftwareUpdate.canInstall
                text: "Actualizar esta noche"
                onClicked: SoftwareUpdate.installTonight()
            }

            PushButton {
                enabled: SoftwareUpdate.canInstall
                text: "Actualizar ahora"
                onClicked: SoftwareUpdate.install()
            }

            CircleButton {
                text: "i"
                onClicked: SoftwareUpdate.openDetails()
            }
        }

        // Por qué no se puede (commits tuyos sin subir, o cambios sin guardar).
        SettingsRow {
            visible: SoftwareUpdate.blockedText !== ""
            glyph: Theme.systemIcons.warning
            title: "Antes de actualizar"
            subtitle: SoftwareUpdate.blockedText
        }

        // El último intento falló (lo dijo update.sh).
        SettingsRow {
            visible: SoftwareUpdate.failureText !== ""
            glyph: Theme.systemIcons.warning
            title: "No se pudo actualizar"
            subtitle: SoftwareUpdate.failureText
        }

        // Qué trae, por temas.
        Item {
            visible: SoftwareUpdate.news.length > 0
            width: parent.width
            height: news.implicitHeight + root.ui.px(26)

            Rectangle {
                x: root.ui.px(12)
                width: parent.width - root.ui.px(24)
                height: 1
                color: Theme.window.separator
            }

            Column {
                id: news

                x: root.ui.px(12)
                y: root.ui.px(13)
                width: parent.width - root.ui.px(24)
                spacing: root.ui.px(10)

                Repeater {
                    model: SoftwareUpdate.news

                    Column {
                        id: topic

                        required property var modelData

                        width: news.width
                        spacing: root.ui.px(2)

                        Label {
                            width: parent.width
                            text: topic.modelData.title
                            color: Theme.window.text
                            font.pixelSize: root.ui.window.fontCaption + 1
                            font.weight: Font.Bold
                        }

                        Label {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                            text: topic.modelData.text
                            color: Theme.window.textMuted
                            font.pixelSize: root.ui.window.fontCaption + 1
                        }
                    }
                }
            }
        }

        // Cuánto tarda, o para cuándo quedó.
        SettingsNote {
            text: SoftwareUpdate.tonight
                ? "Se instalará esta noche, entre las " + SoftwareUpdate.nightFrom + ":00 y las "
                  + SoftwareUpdate.nightTo + ":00, si el equipo está encendido. "
                  + "<a href=\"cancel\">Cancelar</a>"
                : "Una vez descargada, la actualización tarda unos segundos en instalarse y la shell "
                  + "se reinicia sola. <a href=\"details\">Más información…</a>"
            onLinkActivated: link => link === "cancel" ? SoftwareUpdate.cancelTonight()
                                                       : SoftwareUpdate.openDetails()
        }
    }

    // ── Al día ───────────────────────────────────────────────
    SettingsGroup {
        visible: root.view === "current"

        SettingsStatus {
            icon: Theme.systemIcons.upToDate
            tint: Theme.window.tiles.green
            title: "Tus dotfiles están actualizados."
            subtitle: "Dotfiles " + SoftwareUpdate.current

            PushButton {
                enabled: !SoftwareUpdate.checking
                text: SoftwareUpdate.checking ? "Buscando…" : "Buscar actualizaciones"
                onClicked: SoftwareUpdate.check()
            }
        }
    }

    // ── Paquetes que faltan ──────────────────────────────────
    //
    // Pegado a la tarjeta de arriba: sin ellos algo de la shell no funciona.
    SettingsGroup {
        visible: SoftwareUpdate.missing.length > 0 && root.view !== "busy"

        SettingsRow {
            visible: SoftwareUpdate.missingRepo.length > 0
            glyph: Theme.systemIcons.warning
            title: SoftwareUpdate.missingRepo.length === 1 ? "Falta un paquete"
                                                           : "Faltan " + SoftwareUpdate.missingRepo.length + " paquetes"
            subtitle: SoftwareUpdate.missingRepo.join(", ")

            PushButton {
                primary: true
                text: "Instalar"
                onClicked: SoftwareUpdate.installPackages()
            }
        }

        SettingsRow {
            visible: SoftwareUpdate.packagesFailure !== ""
            glyph: Theme.systemIcons.warning
            title: "No se pudieron instalar"
            subtitle: SoftwareUpdate.packagesFailure

            PushButton {
                text: "Copiar comando"
                onClicked: SoftwareUpdate.copyInstallCommand()
            }
        }

        SettingsRow {
            visible: SoftwareUpdate.missingAur.length > 0
            glyph: Theme.systemIcons.warning
            title: "Del AUR: " + SoftwareUpdate.missingAur.join(", ")
            subtitle: "Se instalan desde una terminal, para que los revises antes: " + SoftwareUpdate.installCommand

            PushButton {
                text: "Copiar comando"
                onClicked: SoftwareUpdate.copyInstallCommand()
            }
        }

        SettingsRow {
            visible: SoftwareUpdate.missingPlugins.length > 0
            glyph: Theme.systemIcons.warning
            title: "Falta Liquid Glass en vivo"
            subtitle: "Sin el plugin " + SoftwareUpdate.missingPlugins.join(", ")
                      + ", el vidrio es una foto fija. Se instala desde una terminal y pide tu contraseña: "
                      + SoftwareUpdate.pluginCommand

            PushButton {
                text: "Copiar comando"
                onClicked: SoftwareUpdate.copyPluginCommand()
            }
        }
    }

    // ── Sin conexión ─────────────────────────────────────────
    Label {
        visible: SoftwareUpdate.offline && root.view !== "error" && root.view !== "busy"
        width: parent.width
        leftPadding: root.ui.px(4)
        rightPadding: root.ui.px(4)
        wrapMode: Text.WordWrap
        text: "No se pudo conectar con GitHub" + (SoftwareUpdate.offlineText !== ""
                                                ? " (" + SoftwareUpdate.offlineText + ")" : "")
              + ". Esto es lo último que se sabía."
        color: Theme.colors.warning
        font.pixelSize: root.ui.window.fontCaption
    }

    // ── Instalada ────────────────────────────────────────────
    SettingsGroup {
        visible: SoftwareUpdate.current !== "" && root.view !== "current"

        SettingsRow {
            title: "Instalada"
            value: "Dotfiles " + SoftwareUpdate.current
        }
    }

    // ── Automáticas ──────────────────────────────────────────
    SettingsGroup {
        SettingsRow {
            title: "Actualizaciones automáticas"
            value: SoftwareUpdate.autoCheck ? "Activadas" : "Desactivadas"

            CircleButton {
                text: "i"
                onClicked: SoftwareUpdate.openAutomatic()
            }
        }
    }

    // ── De dónde viene ───────────────────────────────────────
    SettingsGroup {
        visible: SoftwareUpdate.source !== ""

        SettingsNote {
            text: "Tus dotfiles se actualizan desde " + SoftwareUpdate.source
                  + ". <a href=\"source\">Obtén detalles…</a>"
            onLinkActivated: SoftwareUpdate.openSource()
        }
    }

    // ── Ayuda ────────────────────────────────────────────────
    CircleButton {
        visible: SoftwareUpdate.source !== ""
        anchors.right: parent.right
        text: "?"
        onClicked: SoftwareUpdate.openHelp()
    }
}
