pragma ComponentBehavior: Bound

// Ajustes › General › Almacenamiento, como en macOS:
//   - arriba, el disco del sistema: nombre, modelo, "X de Y usados" y la
//     barra de colores con lo que ocupa cada categoría (se va llenando
//     mientras se calcula, como el "Calculando…" de macOS);
//   - Recomendaciones: vaciar la papelera y limpiar la caché de pacman;
//   - la lista de categorías con su tamaño (clic: abre su carpeta);
//   - los demás discos montados.
//
// La página solo pinta: qué se mide y qué se recomienda es de Storage. Aquí
// vive lo de presentación de cada categoría: su nombre, su ícono y su color
// (el mismo en la barra y en la lista).

import QtQuick
import Quickshell.Widgets
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.domain.system

SettingsPage {
    id: root

    Component.onCompleted: Storage.refresh()

    readonly property var looks: ({
        arch: { title: "Arch Linux", icon: Theme.systemIcons.arch.icon, family: Theme.systemIcons.arch.family, color: "#1793d1" },
        apps: { title: "Aplicaciones", icon: Theme.systemIcons.storage.apps, color: Theme.window.tiles.red },
        documents: { title: "Documentos", icon: Theme.systemIcons.storage.documents, color: Theme.window.tiles.orange },
        photos: { title: "Fotos", icon: Theme.systemIcons.storage.photos, color: Theme.window.tiles.yellow },
        music: { title: "Música", icon: Theme.systemIcons.storage.music, color: Theme.window.tiles.pink },
        videos: { title: "Videos", icon: Theme.systemIcons.storage.videos, color: Theme.window.tiles.purple },
        games: { title: "Juegos", icon: Theme.systemIcons.storage.games, color: Theme.window.tiles.green },
        developer: { title: "Desarrollador", icon: Theme.systemIcons.storage.developer, color: Theme.window.tiles.indigo },
        cache: { title: "Caché", icon: Theme.systemIcons.storage.cache, color: Theme.window.tiles.teal },
        trash: { title: "Papelera", icon: Theme.systemIcons.storage.trash, color: Theme.window.tiles.brown },
        packages: { title: "Caché de paquetes", icon: Theme.systemIcons.storage.packages, color: "#64d2ff" },
        other: { title: "Otros archivos", icon: Theme.systemIcons.storage.other, color: Theme.window.tiles.graphite },
        system: { title: "Datos del sistema", icon: Theme.systemIcons.storage.system, color: Theme.window.tiles.gray }
    })

    function look(id) {
        return root.looks[id] ?? { title: id, icon: "", color: Theme.window.tiles.gray };
    }

    function detail(id) {
        switch (id) {
        case "arch": return Storage.packageCount > 0 ? Storage.packageCount + " paquetes de pacman" : "";
        case "apps": return "Flatpak, Snap y AppImage";
        case "documents": return "Documentos, Escritorio y Descargas";
        case "developer": return "Cargo, npm, Go, contenedores…";
        case "cache": return "Miniaturas, navegadores y apps";
        case "packages": return "Las descargas de pacman";
        case "other": return "Lo demás de tu carpeta personal";
        case "system": return "Registros, /var y lo que no cae en otra categoría";
        default: return "";
        }
    }

    // La barra: de la que más ocupa a la que menos, con Datos del sistema al
    // final (como macOS). Mientras se calcula, lo que falta va en gris.
    readonly property var segments: {
        const list = Storage.categories.filter(category => category.bytes > 0 && category.id !== "system")
                                       .sort((a, b) => b.bytes - a.bytes)
                                       .map(category => ({ id: category.id, bytes: category.bytes, color: root.look(category.id).color }));
        const system = Storage.categories.find(category => category.id === "system");
        if (system && system.bytes > 0)
            list.push({ id: "system", bytes: system.bytes, color: root.look("system").color });
        else if (!Storage.scanned && Storage.used > Storage.counted)
            list.push({ id: "pending", bytes: Storage.used - Storage.counted, color: Theme.window.textMuted });
        return list;
    }

    // La lista: en orden alfabético, como macOS. Las vacías no salen.
    readonly property var rows: Storage.categories.filter(category => category.bytes > 0)
                                       .slice()
                                       .sort((a, b) => root.look(a.id).title.localeCompare(root.look(b.id).title, "es"))

    // ── El disco ─────────────────────────────────────────────
    Rectangle {
        width: parent.width
        height: disk.implicitHeight + root.ui.px(32)
        radius: root.ui.window.radius
        color: Theme.window.group
        border.width: 1
        border.color: Theme.window.groupBorder

        Column {
            id: disk

            x: root.ui.px(16)
            y: root.ui.px(16)
            width: parent.width - root.ui.px(32)
            spacing: root.ui.px(12)

            Item {
                width: parent.width
                height: Math.max(driveIcon.height, names.implicitHeight)

                Icon {
                    id: driveIcon

                    anchors.verticalCenter: parent.verticalCenter
                    icon: Theme.systemIcons.internalDrive
                    size: root.ui.px(40)
                    color: Theme.window.textMuted
                }

                Column {
                    id: names

                    anchors.left: driveIcon.right
                    anchors.leftMargin: root.ui.px(12)
                    anchors.right: usage.left
                    anchors.rightMargin: root.ui.px(12)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.ui.px(2)

                    Label {
                        width: parent.width
                        text: Storage.name
                        color: Theme.window.text
                        font.pixelSize: root.ui.window.fontTitle
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        visible: text !== ""
                        text: Storage.diskDescription
                        color: Theme.window.textMuted
                        font.pixelSize: root.ui.window.fontCaption + 1
                        elide: Text.ElideRight
                    }
                }

                Label {
                    id: usage

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Storage.loaded
                          ? Storage.format(Storage.used) + " de " + Storage.format(Storage.capacity) + " usados"
                          : ""
                    color: Theme.window.textMuted
                    font.pixelSize: root.ui.window.fontBody
                }
            }

            // La barra de colores.
            ClippingRectangle {
                id: bar

                width: parent.width
                height: root.ui.px(22)
                radius: root.ui.px(6)
                color: Theme.window.separator

                Row {
                    height: parent.height
                    spacing: 0

                    Repeater {
                        model: root.segments

                        Item {
                            id: segment

                            required property var modelData

                            height: bar.height
                            width: Storage.capacity > 0 ? bar.width * segment.modelData.bytes / Storage.capacity : 0

                            Behavior on width {
                                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                            }

                            Rectangle {
                                anchors.fill: parent
                                // Una rayita del color del fondo entre segmento y segmento.
                                anchors.rightMargin: parent.width > 3 ? 1 : 0
                                color: segment.modelData.color
                                opacity: segment.modelData.id === "pending" ? 0.35 : 1
                            }
                        }
                    }
                }

                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: root.ui.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Storage.loaded && Storage.capacity > 0
                             && bar.width * Storage.free / Storage.capacity > implicitWidth + root.ui.px(16)
                    text: Storage.format(Storage.free) + " disponibles"
                    color: Theme.window.textMuted
                    font.pixelSize: root.ui.window.fontCaption + 1
                }
            }

            // La leyenda: las que más ocupan.
            Flow {
                width: parent.width
                spacing: root.ui.px(14)

                Repeater {
                    model: root.segments.filter(segment => segment.id !== "pending").slice(0, 7)

                    Row {
                        id: key

                        required property var modelData

                        spacing: root.ui.px(5)

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.ui.px(8)
                            height: width
                            radius: width / 2
                            color: key.modelData.color
                        }

                        Label {
                            text: root.look(key.modelData.id).title
                            color: Theme.window.textMuted
                            font.pixelSize: root.ui.window.fontCaption + 1
                        }
                    }
                }

                Row {
                    visible: Storage.scanning
                    spacing: root.ui.px(5)

                    Spinner {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Storage.scanning
                        size: root.ui.px(12)
                        color: Theme.window.textMuted
                    }

                    Label {
                        text: "Calculando…"
                        color: Theme.window.textMuted
                        font.pixelSize: root.ui.window.fontCaption + 1
                    }
                }
            }
        }
    }

    // ── Recomendaciones ──────────────────────────────────────
    SettingsGroup {
        visible: Storage.recommendTrash || Storage.recommendPackages || Storage.cleaning !== "" || Storage.lastError !== ""
        header: "Recomendaciones"
        footer: Storage.lastError

        SettingsRow {
            visible: Storage.recommendTrash || Storage.cleaning === "trash"
            icon: Theme.systemIcons.storage.trash
            tint: Theme.window.tiles.brown
            title: "Vaciar la papelera"
            subtitle: "Ahorra " + Storage.format(Storage.trashBytes) + ". Lo que hay en ella se borra para siempre."

            Spinner {
                visible: Storage.cleaning === "trash"
                size: root.ui.px(15)
                color: Theme.window.textMuted
            }

            PushButton {
                visible: Storage.cleaning !== "trash"
                enabled: Storage.cleaning === ""
                text: "Vaciar…"
                onClicked: Storage.ask("trash")
            }
        }

        SettingsRow {
            visible: Storage.recommendPackages || Storage.cleaning === "packages"
            icon: Theme.systemIcons.storage.packages
            tint: "#64d2ff"
            title: "Limpiar la caché de pacman"
            subtitle: "Ahorra " + Storage.format(Storage.oldPackagesBytes)
                      + ": versiones viejas y paquetes que ya quitaste. Las que tienes instaladas se quedan."

            Spinner {
                visible: Storage.cleaning === "packages"
                size: root.ui.px(15)
                color: Theme.window.textMuted
            }

            PushButton {
                visible: Storage.cleaning !== "packages"
                enabled: Storage.cleaning === ""
                text: "Limpiar…"
                onClicked: Storage.ask("packages")
            }
        }
    }

    // ── Categorías ───────────────────────────────────────────
    SettingsGroup {
        Repeater {
            model: root.rows

            SettingsRow {
                id: row

                required property var modelData

                readonly property var look: root.look(row.modelData.id)

                icon: row.look.icon
                iconFamily: row.look.family ?? Theme.font.icon
                tint: row.look.color
                title: row.look.title
                subtitle: root.detail(row.modelData.id)
                value: Storage.format(row.modelData.bytes)
                clickable: row.modelData.folder !== ""
                onActivated: Storage.open(row.modelData)
            }
        }

        SettingsRow {
            visible: Storage.scanning
            title: "Calculando…"
            subtitle: "Se mide tu carpeta personal con prioridad baja; puede tardar un poco."

            Spinner {
                visible: Storage.scanning
                size: root.ui.px(15)
                color: Theme.window.textMuted
            }
        }
    }

    // ── Otros discos ─────────────────────────────────────────
    SettingsGroup {
        visible: Storage.otherVolumes.length > 0
        header: "Otros discos"

        Repeater {
            model: Storage.otherVolumes

            SettingsRow {
                id: volume

                required property var modelData

                icon: volume.modelData.removable ? Theme.systemIcons.externalDrive : Theme.systemIcons.internalDrive
                tint: volume.modelData.removable ? Theme.window.tiles.orange : Theme.window.tiles.gray
                title: volume.modelData.label || volume.modelData.target.split("/").pop() || volume.modelData.source
                subtitle: [volume.modelData.fstype, volume.modelData.target, volume.modelData.model]
                          .filter(part => part !== "").join(" · ")
                value: Storage.format(volume.modelData.used) + " de " + Storage.format(volume.modelData.size)
                clickable: true
                onActivated: Storage.open({ folder: volume.modelData.target })
            }
        }
    }
}
