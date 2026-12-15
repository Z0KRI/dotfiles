pragma ComponentBehavior: Bound

// (Bound: los delegados de los Repeater pueden leer los id de afuera,
// como `root`, y qmllint lo sabe. A cambio, lo de cada delegado se pide
// con su id: `fila.modelData`, no `modelData` a secas desde un hijo.)

// Ajustes › General › Actualización de software, como en macOS, pero para
// tus dotfiles:
//   - arriba, buscar solo y de qué rama se actualiza;
//   - en medio, lo que pasa ahora: al día, hay cambios (con "Actualizar
//     ahora" y "Más información…"), instalando, o por qué no se puede;
//   - abajo, los paquetes que falten y de dónde viene todo.
//
// La página solo pinta y avisa: qué se puede y qué no lo decide
// SoftwareUpdate. La hoja de "Más información…" la pone la ventana.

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

    // La ruedita de "trabajando", girando.
    component Spinner: Icon {
        icon: Theme.systemIcons.spinner
        size: root.ui.px(15)
        color: Theme.window.textMuted

        RotationAnimation on rotation {
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 1100
        }
    }

    // ── Cómo y de dónde ──────────────────────────────────────
    SettingsGroup {
        ToggleRow {
            title: "Buscar actualizaciones automáticamente"
            subtitle: "Al arrancar la shell y cada 6 horas. Instalar siempre lo decides tú."
            checked: SoftwareUpdate.autoCheck
            onToggled: SoftwareUpdate.setAutoCheck(!SoftwareUpdate.autoCheck)
        }

        SettingsRow {
            visible: SoftwareUpdate.branch !== ""
            glyph: Theme.systemIcons.gitBranch
            title: "Rama"
            value: SoftwareUpdate.branch + (SoftwareUpdate.upstream !== ""
                                            ? " · sigue a " + SoftwareUpdate.upstream : "")
        }
    }

    // ── Buscando por primera vez ─────────────────────────────
    SettingsGroup {
        visible: root.view === "checking"

        SettingsRow {
            title: "Buscando actualizaciones…"

            Spinner {}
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
    SettingsGroup {
        visible: root.view === "busy"
        footer: "La shell se cierra y vuelve sola en unos segundos; tus ventanas no se tocan. "
                + "Al terminar, Ajustes se abre de nuevo aquí."

        SettingsRow {
            icon: Theme.systemIcons.softwareUpdate
            tint: "#8e8e93"
            title: SoftwareUpdate.busyText

            Spinner {}
        }
    }

    // ── Hay cambios ──────────────────────────────────────────
    SettingsGroup {
        visible: root.view === "available"
        footer: SoftwareUpdate.effects.join(" ")

        SettingsRow {
            icon: Theme.systemIcons.softwareUpdate
            tint: "#0a84ff"
            title: "Dotfiles · " + SoftwareUpdate.plural(SoftwareUpdate.behind, "cambio nuevo", "cambios nuevos")
            subtitle: SoftwareUpdate.current + " → " + SoftwareUpdate.latest
                      + (SoftwareUpdate.commits.length > 0
                         ? " · el más reciente " + SoftwareUpdate.ago(SoftwareUpdate.commits[0].date) : "")

            PushButton {
                primary: true
                enabled: SoftwareUpdate.canInstall
                text: "Actualizar ahora"
                onClicked: SoftwareUpdate.install()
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

        SettingsRow {
            title: "Más información…"
            navigates: true
            onActivated: SoftwareUpdate.openDetails()
        }
    }

    // ── Al día ───────────────────────────────────────────────
    Rectangle {
        visible: root.view === "current"
        width: parent.width
        height: current.implicitHeight + root.ui.px(48)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Column {
            id: current

            anchors.centerIn: parent
            width: parent.width - root.ui.px(48)
            spacing: root.ui.px(8)

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                icon: Theme.systemIcons.upToDate
                size: root.ui.px(44)
                color: Theme.colors.success
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Tus dotfiles están al día"
                color: Theme.window.text
                font.pixelSize: root.ui.window.fontTitle
                font.weight: Font.Bold
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: SoftwareUpdate.current + " · " + SoftwareUpdate.currentSubject
                color: Theme.window.textMuted
                font.pixelSize: root.ui.window.fontBody
            }

            Item {
                width: 1
                height: root.ui.px(4)
            }

            PushButton {
                anchors.horizontalCenter: parent.horizontalCenter
                enabled: !SoftwareUpdate.checking
                text: SoftwareUpdate.checking ? "Buscando…" : "Buscar actualizaciones"
                onClicked: SoftwareUpdate.check()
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

    // ── Paquetes que faltan ──────────────────────────────────
    SettingsGroup {
        visible: SoftwareUpdate.missing.length > 0
        header: "Paquetes que faltan"
        footer: "Los pide install.sh y no están instalados. Instalarlos pide tu contraseña "
                + "(sudo), por eso va en una terminal y no aquí."

        SettingsRow {
            glyph: Theme.systemIcons.warning
            title: SoftwareUpdate.missing.map(p => p.name).join(", ")
            subtitle: SoftwareUpdate.missing.some(p => p.source === "aur")
                ? "Algunos son del AUR: install.sh los instala con paru o yay." : ""
        }

        SettingsRow {
            title: SoftwareUpdate.installCommand

            PushButton {
                text: "Copiar comando"
                onClicked: SoftwareUpdate.copyInstallCommand()
            }
        }
    }

    // ── De dónde viene ───────────────────────────────────────
    Column {
        visible: SoftwareUpdate.source !== ""
        width: parent.width
        spacing: root.ui.px(4)

        Label {
            width: parent.width
            leftPadding: root.ui.px(4)
            rightPadding: root.ui.px(4)
            wrapMode: Text.WordWrap
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption
            text: {
                const parts = ["Se actualiza desde " + SoftwareUpdate.source + "."];
                if (SoftwareUpdate.checkedAt > 0)
                    parts.push("Última búsqueda: " + SoftwareUpdate.ago(SoftwareUpdate.checkedAt) + ".");
                const last = SoftwareUpdate.lastInstall;
                if (last)
                    parts.push("Última actualización: " + SoftwareUpdate.ago(last.at) + ", "
                               + SoftwareUpdate.plural(last.count, "cambio", "cambios")
                               + " (" + last.from + " → " + last.to + ").");
                return parts.join(" ");
            }
        }

        Label {
            width: parent.width
            leftPadding: root.ui.px(4)
            rightPadding: root.ui.px(4)
            wrapMode: Text.WordWrap
            color: Theme.window.textMuted
            font.pixelSize: root.ui.window.fontCaption
            text: "En otro equipo, o desde una terminal: ./update.sh en la carpeta de tus dotfiles."
        }
    }
}
