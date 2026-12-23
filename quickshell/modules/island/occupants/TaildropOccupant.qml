// Taildrop en la isla: tu AirDrop. Cuatro momentos, un solo ocupante.
//
//   pick      La hoja de AirDrop. La isla se abre con tus dispositivos en
//             círculos. Llegas aquí de dos formas:
//             Archivos o carpetas: las carpetas viajan comprimidas y del
//             otro lado se descomprimen solas.
//               - Arrastrando archivos hacia la isla: los sueltas sobre un
//                 círculo y se mandan. Cada círculo es su propia zona para
//                 soltar (DropArea) y se pinta de azul al pasar por encima.
//               - Desde Nautilus (clic derecho › Enviar con Tailscale): los
//                 archivos ya vienen, solo haces clic en un círculo.
//             Un clic en la isla fuera de los círculos, o la ×, cancela.
//
//   send      Plegada: "Enviando a iPhone" con un aro azul que se llena.
//             Si hay carpetas, primero dice "Comprimiendo".
//
//   received  "Recibiste foto.jpg" (o la carpeta "Fotos"), unos segundos.
//             Pasa el ratón y se abre con la miniatura (si es imagen) y los
//             botones Abrir y Mostrar en carpeta, como el aviso de AirDrop en
//             la Mac.
//
//   sent / failed   "Enviado a iPhone" con una palomita, o lo que falló.
//
// Prioridad: eligiendo, la isla es suya (desplegada sube sola a 1000). El
// aviso de recibido (95) va por debajo de las notificaciones y por encima de
// los aparatos; el envío en curso (78) se deja tapar por casi todo y vuelve.
//
// Todo lo que decide —qué es una tanda, cuándo se cierra la hoja, la fila de
// envíos— está en domain/taildrop/Taildrop.qml. Aquí solo se enseña.

import QtQuick
import Quickshell
import qs.domain.island
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.utils
import qs.domain.taildrop

IslandOccupant {
    id: root

    // Las medidas del monitor donde sale la isla (el enfocado). El ocupante
    // pide su tamaño antes de que exista la vista (ver Metrics.qml).
    readonly property Metrics ui: Theme.metricsFor(IslandState.screenName)

    readonly property var icons: Theme.systemIcons.taildrop

    // El azul de AirDrop.
    readonly property color blue: "#0a84ff"

    name: "taildrop"
    priority: root.phase === "send" ? 78 : 95

    // De acompañante, en la pastilla de la derecha: el de Taildrop.
    compactGlyph: root.icons.icon

    // ── en qué momento está ───────────────────────────────────────

    // El último aviso: { kind: "received", batch } o { kind: "sent"|"failed",
    // result }. null = ninguno.
    property var notice: null

    readonly property string phase: {
        if (Taildrop.picking)
            return "pick";
        if (Taildrop.job !== null)
            return "send";
        return root.notice ? root.notice.kind : "";
    }

    active: root.phase !== ""

    // Eligiendo se abre solo y se queda abierta; el aviso de recibido se abre
    // al pasar el ratón.
    expandable: root.phase === "pick" || root.phase === "received"
    expandOnHover: root.phase === "received"

    onPhaseChanged: root.expanded = root.phase === "pick"

    // El clic en la isla fuera de los círculos la pliega (lo hace la isla con
    // cualquier ocupante que no se abre con el ratón). Eligiendo, plegarse no
    // tiene sentido: es cancelar.
    onExpandedChanged: {
        if (root.phase === "pick" && !root.expanded)
            Taildrop.cancel();
    }

    Connections {
        target: Taildrop

        function onReceived(batch) {
            root.notice = { kind: "received", batch: batch };
            noticeTimer.interval = 6000;
            noticeTimer.restart();
        }

        function onFinished(result) {
            root.notice = { kind: result.ok ? "sent" : "failed", result: result };
            noticeTimer.interval = result.ok ? 3200 : 5500;
            noticeTimer.restart();
        }
    }

    // El aviso se va solo, pero no mientras lo estés mirando.
    Timer {
        id: noticeTimer
        onTriggered: {
            if (root.isExpanded || root.pointerInside) {
                noticeTimer.restart();
                return;
            }
            root.notice = null;
        }
    }

    // ── los textos de cada momento ────────────────────────────────

    readonly property var batch: root.notice && root.notice.kind === "received" ? root.notice.batch : null
    readonly property var result: root.notice && root.notice.kind !== "received" ? root.notice.result : null

    function countText(count): string {
        return count === 1 ? "1 archivo" : count + " archivos";
    }

    // Lo recibido, en palabras: "3 archivos", "2 carpetas",
    // "1 carpeta y 2 archivos".
    function itemsText(batch): string {
        const folders = batch.folderCount ?? 0;
        const files = batch.count - folders;
        const folderText = folders === 1 ? "1 carpeta" : folders + " carpetas";
        if (folders === 0)
            return root.countText(files);
        if (files === 0)
            return folderText;
        return folderText + " y " + root.countText(files);
    }

    // "48 KB", "2,3 MB".
    function sizeText(bytes): string {
        const units = ["bytes", "KB", "MB", "GB", "TB"];
        let value = bytes;
        let unit = 0;
        while (value >= 1000 && unit < units.length - 1) {
            value /= 1000;
            unit++;
        }
        const shown = unit === 0 || value >= 10 ? Math.round(value) : value.toFixed(1).replace(".", ",");
        return shown + " " + units[unit];
    }

    readonly property string peekGlyph: {
        switch (root.phase) {
        case "send":
            return root.icons.send;
        case "received":
            return root.icons.received;
        case "sent":
            return root.icons.done;
        case "failed":
            return root.icons.failed;
        }
        return root.icons.icon;
    }

    readonly property color peekTint: root.phase === "failed" ? Theme.colors.error
                                      : root.phase === "sent" ? Theme.island.callGreen
                                      : root.blue

    // Cada caso revisa que su objeto exista: al terminar un envío, `job` se
    // vuelve null y este texto puede recalcularse un instante antes que
    // `phase`, todavía con "send".
    readonly property string peekTitle: {
        const job = Taildrop.job;
        switch (root.phase) {
        case "send":
            return job ? "Enviando a " + job.device.name : "";
        case "received":
            if (!root.batch)
                return "";
            return root.batch.count === 1 ? root.batch.names[0] : "Recibiste " + root.itemsText(root.batch);
        case "sent":
            return root.result ? "Enviado a " + root.result.device : "";
        case "failed":
            return root.result ? root.result.message : "";
        }
        return "";
    }

    readonly property string peekDetail: {
        switch (root.phase) {
        case "send":
            return Taildrop.compressing ? "Comprimiendo" : Math.round(Taildrop.progress * 100) + "%";
        case "received":
            if (!root.batch || root.batch.count !== 1)
                return "";
            return root.batch.folders[0] ? "Carpeta recibida" : "Recibido";
        case "sent":
            return root.result && root.result.count > 1 ? root.countText(root.result.count) : "";
        }
        return "";
    }

    // El ancho con la misma cuenta que los avisos de aparatos. Al enviar se
    // mide con "100%" para que la isla no baile mientras sube el número.
    PeekWidth {
        id: measure
        ui: root.ui
        title: root.peekTitle
        detailText: root.phase === "send" && !Taildrop.compressing ? "100%" : root.peekDetail
        detailRing: root.phase === "send" && !Taildrop.compressing
    }

    contentWidth: measure.width
    contentHeight: root.ui.island.closedHeight

    // ── desplegada ────────────────────────────────────────────────
    expandedWidth: root.ui.island.openWidth
    expandedHeight: root.phase === "pick"
        ? root.ui.px(156) + root.ui.island.openTopRadius
        : root.ui.px(104) + root.ui.island.openTopRadius

    expandedView: root.phase === "pick" ? sheet : details

    // ── plegada: ícono, texto y, al enviar, el aro ───────────────
    view: Component {
        Item {
            anchors.fill: parent

            Icon {
                id: glyph

                anchors.left: parent.left
                anchors.leftMargin: root.ui.island.peekEdge
                anchors.verticalCenter: parent.verticalCenter

                width: root.ui.island.peekGlyph
                height: root.ui.island.peekGlyph
                icon: root.peekGlyph
                size: root.ui.island.peekGlyph
                color: root.peekTint
            }

            Label {
                anchors.left: glyph.right
                anchors.leftMargin: root.ui.island.peekGap
                anchors.right: detail.left
                anchors.rightMargin: root.ui.island.peekSplit
                anchors.verticalCenter: parent.verticalCenter

                text: root.peekTitle
                elide: Text.ElideMiddle
                color: Theme.island.fg
                font.pixelSize: root.ui.island.peekText
                font.weight: Font.DemiBold
            }

            Row {
                id: detail

                anchors.right: parent.right
                anchors.rightMargin: root.ui.island.peekEdge
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.ui.island.peekIconGap

                RingMeter {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.phase === "send" && !Taildrop.compressing
                    level: Taildrop.progress
                    tint: root.blue
                    fontSize: root.ui.island.peekText
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.peekDetail !== ""
                    text: root.peekDetail
                    color: Theme.island.muted
                    font.pixelSize: root.ui.island.peekText
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    // ── la hoja: tus dispositivos ────────────────────────────────

    // Lo que hay que enviar, en una línea.
    readonly property string sheetTitle: {
        const files = Taildrop.pending;
        if (Taildrop.dragging || files.length === 0)
            return "Suelta sobre un dispositivo";
        if (files.length === 1)
            return "Enviar «" + files[0].split("/").pop() + "»";
        return "Enviar " + root.countText(files.length);
    }

    // Lo que dice la hoja cuando no hay círculos que enseñar.
    readonly property string sheetEmpty: {
        if (Taildrop.problem !== "")
            return Taildrop.problem;
        if (!Taildrop.devicesLoaded)
            return "Buscando tus dispositivos…";
        return "No hay otros dispositivos tuyos en Tailscale";
    }

    // Los dispositivos por IP. El modelo son las IP (ver la lista de abajo).
    readonly property var deviceByIp: {
        const map = {};
        for (const device of Taildrop.devices)
            map[device.ip] = device;
        return map;
    }

    readonly property int bubble: root.ui.px(54)
    readonly property int cell: root.ui.px(92)

    Component {
        id: sheet

        Item {
            anchors.fill: parent
            anchors.topMargin: root.ui.island.openTopRadius
            anchors.leftMargin: root.ui.px(26)
            anchors.rightMargin: root.ui.px(18)
            anchors.bottomMargin: root.ui.px(14)

            // Arriba: qué vas a mandar, y la × para cancelar.
            Icon {
                id: sheetGlyph

                anchors.left: parent.left
                anchors.verticalCenter: sheetHeading.verticalCenter

                icon: root.icons.icon
                size: root.ui.px(16)
                color: root.blue
            }

            Label {
                id: sheetHeading

                anchors.left: sheetGlyph.right
                anchors.leftMargin: root.ui.px(8)
                anchors.right: closeButton.left
                anchors.rightMargin: root.ui.px(12)
                anchors.verticalCenter: closeButton.verticalCenter

                text: root.sheetTitle
                elide: Text.ElideMiddle
                color: Theme.island.fg
                font.pixelSize: root.ui.text(14)
                font.weight: Font.DemiBold
            }

            IslandButton {
                id: closeButton

                anchors.right: parent.right
                anchors.top: parent.top

                width: root.ui.px(26)
                height: root.ui.px(26)
                icon: root.icons.cancel
                iconSize: root.ui.px(14)
                hint: "Cancelar"
                onTapped: Taildrop.cancel()
            }

            // Los círculos, centrados. Si son más de los que caben, se
            // desplazan de lado.
            ListView {
                id: devices

                anchors.top: closeButton.bottom
                anchors.topMargin: root.ui.px(10)
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter

                width: Math.min(parent.width, contentWidth)
                orientation: ListView.Horizontal
                interactive: contentWidth > width
                clip: true

                // Las IP y no los dispositivos: Taildrop.devices es un arreglo
                // NUEVO cada 5 s, y como modelo tal cual el ListView
                // recrearía todos los círculos — justo el que tienes debajo
                // con el arrastre. ScriptModel con las IP solo agrega o quita
                // lo que cambió (lo mismo que la lista de Wi-Fi).
                model: ScriptModel {
                    values: Taildrop.devices.map(device => device.ip)
                }

                delegate: Item {
                    id: cell

                    required property var modelData
                    readonly property var device: root.deviceByIp[cell.modelData] ?? null

                    // El arrastre está encima, o el ratón.
                    property bool over: false
                    readonly property bool lit: cell.over || hover.hovered

                    width: root.cell
                    height: devices.height
                    opacity: cell.device && cell.device.online ? 1 : 0.45

                    HoverHandler {
                        id: hover
                        cursorShape: Taildrop.pending.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }

                    // Clic: manda lo que estaba esperando (lo de Nautilus, o
                    // lo que soltaste fuera de un círculo).
                    TapHandler {
                        onTapped: Taildrop.sendTo(cell.device)
                    }

                    DropArea {
                        anchors.fill: parent

                        onEntered: drag => {
                            if (!drag.hasUrls) {
                                drag.accepted = false;
                                return;
                            }
                            drag.accept(Qt.CopyAction);
                            cell.over = true;
                            Taildrop.dragEnter("device:" + cell.modelData);
                        }

                        onExited: {
                            cell.over = false;
                            Taildrop.dragLeave("device:" + cell.modelData);
                        }

                        onDropped: drop => {
                            cell.over = false;
                            drop.accept(Qt.CopyAction);
                            Taildrop.drop(Taildrop.pathsFromUrls(drop.urls), cell.device);
                        }
                    }

                    Rectangle {
                        id: circle

                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top

                        width: root.bubble
                        height: root.bubble
                        radius: width / 2
                        color: cell.lit ? root.blue : Qt.rgba(1, 1, 1, 0.12)
                        scale: cell.over ? 1.08 : 1

                        Behavior on color {
                            ColorAnimation { duration: 140 }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.island.contentDuration
                                easing.type: Easing.OutBack
                                easing.overshoot: Theme.island.openOvershoot
                            }
                        }

                        Icon {
                            anchors.centerIn: parent
                            icon: cell.device ? (root.icons.device[cell.device.kind] ?? root.icons.device.desktop) : ""
                            size: root.ui.px(24)
                            color: Theme.island.fg
                        }

                        // El puntito verde de "en línea", abajo a la derecha.
                        Rectangle {
                            visible: cell.device ? cell.device.online : false
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: root.ui.px(2)
                            anchors.bottomMargin: root.ui.px(2)

                            width: root.ui.px(12)
                            height: root.ui.px(12)
                            radius: width / 2
                            color: Theme.island.callGreen
                            border.width: root.ui.px(2)
                            border.color: Theme.island.bg
                        }
                    }

                    Label {
                        id: deviceName

                        anchors.top: circle.bottom
                        anchors.topMargin: root.ui.px(7)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - root.ui.px(6)

                        horizontalAlignment: Text.AlignHCenter
                        text: cell.device ? cell.device.name : ""
                        elide: Text.ElideRight
                        color: Theme.island.fg
                        font.pixelSize: root.ui.text(12)
                        font.weight: Font.DemiBold
                    }

                    Label {
                        anchors.top: deviceName.bottom
                        anchors.topMargin: root.ui.px(1)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - root.ui.px(6)

                        horizontalAlignment: Text.AlignHCenter
                        text: cell.device ? cell.device.state : ""
                        elide: Text.ElideRight
                        color: Theme.island.muted
                        font.pixelSize: root.ui.text(10)
                    }
                }
            }

            // Sin círculos: por qué.
            Label {
                visible: devices.count === 0
                anchors.centerIn: devices.parent
                anchors.verticalCenterOffset: root.ui.px(12)

                text: root.sheetEmpty
                color: Theme.island.muted
                font.pixelSize: root.ui.text(13)
            }
        }
    }

    // ── el aviso de recibido, abierto ─────────────────────────────

    readonly property bool single: root.batch !== null && root.batch.count === 1
    readonly property string firstPath: root.batch ? root.batch.paths[0] : ""
    readonly property bool singleFolder: root.single && root.batch.folders[0] === true
    readonly property bool isImage: root.single && !root.singleFolder
        && /\.(png|jpe?g|webp|gif|bmp|avif|svg)$/i.test(root.firstPath)

    Component {
        id: details

        Item {
            anchors.fill: parent
            anchors.topMargin: root.ui.island.openTopRadius
            anchors.leftMargin: root.ui.island.openStart
            anchors.rightMargin: root.ui.island.openEnd
            anchors.bottomMargin: root.ui.px(14)

            // A la izquierda, la miniatura si es una imagen; si no, el ícono
            // del archivo en un cuadro azul.
            Rectangle {
                id: preview

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                width: root.ui.px(72)
                height: root.ui.px(72)
                radius: root.ui.px(12)
                color: root.blue
                clip: true

                Icon {
                    anchors.centerIn: parent
                    visible: thumbnail.status !== Image.Ready
                    icon: root.singleFolder ? root.icons.folder
                        : root.single ? root.icons.file
                        : root.icons.files
                    size: root.ui.px(30)
                    color: Theme.island.fg
                }

                Image {
                    id: thumbnail

                    anchors.fill: parent
                    visible: thumbnail.status === Image.Ready
                    // Cada pedazo de la ruta codificado: un "#" o un "%" en el
                    // nombre romperían la URL.
                    source: root.isImage
                        ? "file://" + root.firstPath.split("/").map(encodeURIComponent).join("/")
                        : ""
                    sourceSize.width: root.ui.px(144)
                    sourceSize.height: root.ui.px(144)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            Column {
                anchors.left: preview.right
                anchors.leftMargin: root.ui.island.openGap
                anchors.right: parent.right
                anchors.top: preview.top
                spacing: root.ui.px(2)

                Label {
                    width: parent.width
                    text: root.batch
                        ? (root.single ? root.batch.names[0] : "Recibiste " + root.itemsText(root.batch))
                        : ""
                    elide: Text.ElideMiddle
                    color: Theme.island.fg
                    font.pixelSize: root.ui.island.openTitle
                    font.weight: Font.DemiBold
                }

                Label {
                    width: parent.width
                    text: root.batch
                        ? (root.singleFolder ? "Carpeta recibida en " : "En ") + Taildrop.downloadName
                          + " · " + root.sizeText(root.batch.size)
                        : ""
                    elide: Text.ElideRight
                    color: Theme.island.muted
                    font.pixelSize: root.ui.island.openSubtitle
                }
            }

            Row {
                anchors.left: preview.right
                anchors.leftMargin: root.ui.island.openGap
                anchors.bottom: preview.bottom
                spacing: root.ui.px(8)

                IslandButton {
                    height: root.ui.px(30)
                    text: root.single ? "Abrir" : "Abrir " + Taildrop.downloadName
                    tint: root.blue
                    fontSize: root.ui.text(12)
                    bold: true
                    onTapped: {
                        if (root.singleFolder)
                            Taildrop.openFolder(root.firstPath);
                        else if (root.single)
                            Taildrop.open(root.firstPath);
                        else
                            Taildrop.openDownloads();
                        root.notice = null;
                    }
                }

                IslandButton {
                    height: root.ui.px(30)
                    text: "Mostrar en carpeta"
                    fontSize: root.ui.text(12)
                    onTapped: {
                        Taildrop.reveal(root.firstPath);
                        root.notice = null;
                    }
                }
            }
        }
    }
}
