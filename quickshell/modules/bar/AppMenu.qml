pragma ComponentBehavior: Bound

// Menú de la app activa: lo que sale al tocar su nombre en la barra. Las
// opciones del Monitor del sistema, sobre el proceso de esa ventana:
//
//   Zen                                   PID 3626
//   En espera · 1.9 % de CPU · 28.2 MB
//   ──────────
//   Propiedades                           ›
//   Mapas de memoria                      ›
//   Archivos abiertos                     ›
//   ──────────
//   Cambiar prioridad              Normal ›
//   Fijar afinidad…                       ›
//   ──────────
//   Pausar
//   Reanudar
//   ──────────
//   Terminar…
//   Forzar detención…
//
// Las que llevan › abren una página dentro del mismo menú, como el Centro de
// control; Terminar… y Forzar detención… piden confirmación ahí mismo.
//
// Cuelga de la pestaña izquierda, como los menús de la derecha (batería,
// reloj), con el mismo vidrio: negro arriba y se vuelve vidrio hacia abajo
// (BarFrame lo pone en el cajón `leftPanel`). Declara QUÉ hay; lo que hace
// cada opción y lo que se permite vive en domain/system/AppProcess.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.organisms
import qs.core.components.templates
import qs.domain.system

FrameDrawer {
    id: root

    // La ventana activa de su monitor: la pone BarFrame.
    property string address: ""
    property string appName: ""

    // La ventana con la que se abrió el menú, y su nombre. Se guardan al
    // abrir: el menú habla de ella aunque el foco cambie después.
    property string target: ""
    property string targetName: ""

    // "home", "properties", "maps", "files", "priority", "affinity",
    // "confirmEnd" o "confirmKill".
    property string page: "home"

    // Los CPU marcados en la página de afinidad (se aplican con "Aplicar").
    property var picked: []

    panelWidth: root.ui.px(280)
    padding: root.ui.px(12)

    // Nace al abrirse (el marco lo crea solo mientras se ve).
    Component.onCompleted: {
        root.target = root.address;
        root.targetName = root.appName;
        AppProcess.openFor(root.target);
    }

    // Pasaste a OTRA ventana con el menú abierto: lo que dice ya no es de la
    // activa, así que se cierra. Un vacío momentáneo no cuenta.
    //
    // OJO: al nacer, `address` recibe su primer valor ANTES de onCompleted
    // (con `target` todavía vacío); eso no es "otra ventana". Y el cierre va
    // diferido: pedido aquí mismo, cambiaba `drawer` en medio de la
    // actualización de leftPanelOpen que creó este menú, QML cortaba el
    // ciclo y el cajón se quedaba abierto sin poder cerrarse.
    onAddressChanged: {
        if (root.target === "" || root.address === "" || root.address === root.target)
            return;
        Qt.callLater(root.close);
    }

    // En vivo, como el Monitor del sistema: el estado, la CPU y la memoria se
    // vuelven a leer cada 2 s mientras ves el inicio o Propiedades.
    Timer {
        interval: 2000
        repeat: true
        running: root.open && AppProcess.ready && (root.page === "home" || root.page === "properties")
        onTriggered: AppProcess.refresh()
    }

    // ── Piezas ──────────────────────────────────────────────────────────

    // Las filas: como las del menú de Arch, en blanco sobre el negro.
    component Entry: MenuItem {
        implicitHeight: ui.px(32)
        radius: ui.px(9)
        contentColor: Theme.glass.content
    }

    // Texto gris chico, como en los menús de macOS.
    component Caption: Label {
        width: parent ? parent.width : implicitWidth
        color: Theme.glass.contentMuted
        font.pixelSize: root.ui.window.fontCaption + 1
        wrapMode: Text.WordWrap
    }

    // Un dato de Propiedades: nombre a la izquierda, valor a la derecha.
    component Fact: Item {
        id: fact

        property string label: ""
        property string value: ""

        width: parent ? parent.width : implicitWidth
        height: Math.max(factLabel.implicitHeight, factValue.implicitHeight) + root.ui.px(6)

        Label {
            id: factLabel

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: fact.label
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.window.fontBody - 1
        }

        Label {
            id: factValue

            anchors.left: factLabel.right
            anchors.leftMargin: root.ui.px(10)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: fact.value || "—"
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontBody - 1
            elide: Text.ElideLeft
        }
    }

    // Un dato largo (rutas, línea de comandos): el nombre arriba y el valor
    // abajo, en varias líneas.
    component LongFact: Column {
        id: longFact

        property string label: ""
        property string value: ""

        width: parent ? parent.width : implicitWidth
        topPadding: root.ui.px(4)
        spacing: root.ui.px(2)

        Label {
            text: longFact.label
            color: Theme.glass.contentMuted
            font.pixelSize: root.ui.window.fontBody - 1
        }

        Label {
            width: parent.width
            text: longFact.value || "—"
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontCaption + 1
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    // Botón en cápsula sobre el negro. El destructivo, en rojo.
    component ActionButton: Rectangle {
        id: button

        property string text: ""
        property bool destructive: false
        property bool primary: false

        signal clicked()

        implicitWidth: buttonLabel.implicitWidth + root.ui.px(24)
        implicitHeight: root.ui.px(28)
        radius: height / 2
        opacity: button.enabled ? 1 : 0.4
        color: button.destructive ? Theme.glass.destructive
             : button.primary ? Theme.colors.accent
             : (buttonHover.hovered ? Theme.glass.tileHover : Theme.glass.control)

        Label {
            id: buttonLabel

            anchors.centerIn: parent
            text: button.text
            color: "white"
            font.pixelSize: root.ui.window.fontBody - 1
            font.weight: Font.Medium
        }

        HoverHandler {
            id: buttonHover
            enabled: button.enabled
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            enabled: button.enabled
            onTapped: button.clicked()
        }
    }

    // ── Inicio ──────────────────────────────────────────────────────────
    Column {
        width: parent.width
        visible: root.page === "home"

        // El nombre de la app y su PID.
        Item {
            width: parent.width
            height: title.implicitHeight + root.ui.px(4)

            Label {
                id: title

                anchors.left: parent.left
                anchors.right: pidLabel.left
                anchors.rightMargin: root.ui.px(8)
                anchors.leftMargin: root.ui.px(6)
                text: root.targetName
                color: Theme.glass.content
                font.pixelSize: root.ui.window.fontBody + 1
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Label {
                id: pidLabel

                anchors.right: parent.right
                anchors.rightMargin: root.ui.px(6)
                anchors.verticalCenter: title.verticalCenter
                visible: AppProcess.pid > 0
                text: "PID " + AppProcess.pid
                color: Theme.glass.contentMuted
                font.pixelSize: root.ui.window.fontCaption + 1
            }
        }

        Caption {
            leftPadding: root.ui.px(6)
            rightPadding: root.ui.px(6)
            bottomPadding: root.ui.px(2)
            text: {
                if (AppProcess.looking)
                    return "Buscando su proceso…";
                if (AppProcess.notFound)
                    return "No se encontró el proceso de esta ventana.";
                if (AppProcess.gone)
                    return "La app ya se cerró.";
                if (!AppProcess.loaded)
                    return "Leyendo…";
                return AppProcess.stateLabel + " · " + AppProcess.cpu + " de CPU · " + AppProcess.memory;
            }
        }

        Separator {}

        Entry {
            icon: Theme.systemIcons.info
            text: "Propiedades"
            shortcut: "›"
            enabled: AppProcess.ready
            onTriggered: root.page = "properties"
        }

        Entry {
            icon: Theme.systemIcons.memory
            text: "Mapas de memoria"
            shortcut: "›"
            enabled: AppProcess.ready
            onTriggered: {
                AppProcess.loadMaps();
                root.page = "maps";
            }
        }

        Entry {
            icon: Theme.systemIcons.openFiles
            text: "Archivos abiertos"
            shortcut: "›"
            enabled: AppProcess.ready
            onTriggered: {
                AppProcess.loadFiles();
                root.page = "files";
            }
        }

        Separator {}

        Entry {
            icon: Theme.systemIcons.upDown
            text: "Cambiar prioridad"
            shortcut: AppProcess.ready ? AppProcess.priorityLabel + "  ›" : "›"
            enabled: AppProcess.ready
            onTriggered: root.page = "priority"
        }

        Entry {
            icon: Theme.systemIcons.cpu
            text: "Fijar afinidad…"
            shortcut: "›"
            enabled: AppProcess.ready && AppProcess.cpuCount > 1
            onTriggered: {
                root.picked = AppProcess.affinity.slice();
                root.page = "affinity";
            }
        }

        Separator {}

        Entry {
            icon: Theme.systemIcons.pause
            text: "Pausar"
            enabled: AppProcess.canPause
            onTriggered: root.run(() => AppProcess.pause())
        }

        Entry {
            icon: Theme.systemIcons.play
            text: "Reanudar"
            enabled: AppProcess.canResume
            onTriggered: root.run(() => AppProcess.resume())
        }

        Separator {}

        Entry {
            icon: Theme.systemIcons.xMark
            text: "Terminar…"
            enabled: AppProcess.canEnd
            onTriggered: root.page = "confirmEnd"
        }

        Entry {
            icon: Theme.systemIcons.forceQuit
            text: "Forzar detención…"
            enabled: AppProcess.canEnd
            onTriggered: root.page = "confirmKill"
        }

        Caption {
            visible: AppProcess.isShell
            leftPadding: root.ui.px(6)
            rightPadding: root.ui.px(6)
            topPadding: root.ui.px(4)
            text: "Es tu propia shell: pausarla o cerrarla congelaría la barra."
        }
    }

    // ── Propiedades ─────────────────────────────────────────────────────
    PanelPage {
        visible: root.page === "properties"
        title: "Propiedades"
        onBack: root.page = "home"

        Fact { label: "Proceso"; value: AppProcess.processName }
        Fact { label: "Usuario"; value: AppProcess.user }
        Fact { label: "Estado"; value: AppProcess.stateLabel }
        Fact { label: "Memoria"; value: AppProcess.memory }
        Fact { label: "Memoria virtual"; value: AppProcess.virtualMemory }
        Fact { label: "Memoria compartida"; value: AppProcess.sharedMemory }
        Fact { label: "CPU"; value: AppProcess.cpu }
        Fact { label: "Tiempo de CPU"; value: AppProcess.cpuTime }
        Fact { label: "Iniciado"; value: AppProcess.started }
        Fact { label: "Prioridad"; value: AppProcess.priorityLabel + " (nice " + AppProcess.nice + ")" }
        Fact { label: "Hilos"; value: String(AppProcess.threads) }
        Fact { label: "PID"; value: String(AppProcess.pid) }
        LongFact { label: "Ejecutable"; value: AppProcess.executable }
        LongFact { label: "Línea de comandos"; value: AppProcess.command }
    }

    // ── Mapas de memoria ────────────────────────────────────────────────
    PanelPage {
        visible: root.page === "maps"
        title: "Mapas de memoria"
        onBack: root.page = "home"

        Caption {
            bottomPadding: root.ui.px(4)
            text: AppProcess.mapsLoading ? "Leyendo…"
                : AppProcess.maps.length === 0 ? "No se pudo leer: el proceso es de otro usuario o ya se cerró."
                : "La memoria que ocupa cada archivo, de mayor a menor."
        }

        ListView {
            width: parent.width
            height: Math.min(contentHeight, root.ui.px(340))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: AppProcess.maps

            delegate: Item {
                id: mapRow

                required property var modelData

                width: ListView.view.width
                height: root.ui.px(36)

                Column {
                    anchors.left: parent.left
                    anchors.right: mapSize.left
                    anchors.rightMargin: root.ui.px(8)
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: mapRow.modelData.name
                        color: Theme.glass.content
                        font.pixelSize: root.ui.window.fontBody - 1
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        visible: mapRow.modelData.path !== ""
                        text: mapRow.modelData.path
                        color: Theme.glass.contentMuted
                        font.pixelSize: root.ui.window.fontCaption
                        elide: Text.ElideMiddle
                    }
                }

                Label {
                    id: mapSize

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: mapRow.modelData.size
                    color: Theme.glass.contentMuted
                    font.pixelSize: root.ui.window.fontCaption + 1
                }
            }
        }
    }

    // ── Archivos abiertos ───────────────────────────────────────────────
    PanelPage {
        visible: root.page === "files"
        title: "Archivos abiertos"
        onBack: root.page = "home"

        Caption {
            bottomPadding: root.ui.px(4)
            text: AppProcess.filesLoading ? "Leyendo…"
                : AppProcess.files.length === 0 ? "No se pudo leer: el proceso es de otro usuario o ya se cerró."
                : AppProcess.filesTotal + " abiertos"
                  + (AppProcess.filesTotal > AppProcess.files.length ? " (se muestran los primeros " + AppProcess.files.length + ")" : "")
        }

        ListView {
            width: parent.width
            height: Math.min(contentHeight, root.ui.px(340))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: AppProcess.files

            delegate: Item {
                id: fileRow

                required property var modelData

                width: ListView.view.width
                height: root.ui.px(36)

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: fileRow.modelData.name
                        color: Theme.glass.content
                        font.pixelSize: root.ui.window.fontBody - 1
                        elide: Text.ElideMiddle
                    }

                    Label {
                        width: parent.width
                        text: fileRow.modelData.kind + " · descriptor " + fileRow.modelData.fd
                        color: Theme.glass.contentMuted
                        font.pixelSize: root.ui.window.fontCaption
                    }
                }
            }
        }
    }

    // ── Cambiar prioridad ───────────────────────────────────────────────
    PanelPage {
        visible: root.page === "priority"
        title: "Cambiar prioridad"
        onBack: root.page = "home"

        Repeater {
            model: AppProcess.priorities

            ChoiceRow {
                id: choice

                required property var modelData
                readonly property bool asks: AppProcess.needsPassword(choice.modelData.nice)

                contentColor: Theme.glass.content
                selected: AppProcess.nice === choice.modelData.nice
                icon: choice.selected ? Theme.systemIcons.check : ""
                text: choice.modelData.label
                subtitle: "nice " + choice.modelData.nice + (choice.asks ? " · pide contraseña" : "")

                // Si pide contraseña, el menú se cierra antes: mientras está
                // abierto se queda con el teclado y no podrías escribirla.
                onTriggered: {
                    const nice = choice.modelData.nice;
                    if (choice.asks)
                        root.run(() => AppProcess.setPriority(nice));
                    else
                        AppProcess.setPriority(nice);
                }
            }
        }

        Caption {
            topPadding: root.ui.px(4)
            text: "Más alta = el sistema le da más tiempo de CPU frente a las demás apps."
        }
    }

    // ── Fijar afinidad ──────────────────────────────────────────────────
    PanelPage {
        visible: root.page === "affinity"
        title: "Fijar afinidad"
        onBack: root.page = "home"
        bodySpacing: root.ui.px(8)

        Caption {
            text: "En qué núcleos del procesador puede correr. Al menos uno."
        }

        Flow {
            width: parent.width
            spacing: root.ui.px(6)

            Repeater {
                model: AppProcess.cpuCount

                Rectangle {
                    id: core

                    required property int index
                    readonly property bool on: root.picked.indexOf(core.index) >= 0

                    width: root.ui.px(56)
                    height: root.ui.px(30)
                    radius: root.ui.px(8)
                    color: core.on ? Theme.colors.accent
                         : (coreHover.hovered ? Theme.glass.tileHover : Theme.glass.control)

                    Label {
                        anchors.centerIn: parent
                        text: "CPU " + (core.index + 1)
                        color: "white"
                        font.pixelSize: root.ui.window.fontCaption + 1
                        font.weight: core.on ? Font.DemiBold : Font.Normal
                    }

                    HoverHandler {
                        id: coreHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: {
                            const next = root.picked.filter(c => c !== core.index);
                            if (!core.on)
                                next.push(core.index);
                            root.picked = next;
                        }
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            spacing: root.ui.px(8)
            topPadding: root.ui.px(4)

            ActionButton {
                text: "Todos"
                onClicked: root.picked = Array.from({ length: AppProcess.cpuCount }, (_, i) => i)
            }

            ActionButton {
                text: "Aplicar"
                primary: true
                enabled: root.picked.length > 0
                         && root.picked.slice().sort().join(",") !== AppProcess.affinity.slice().sort().join(",")
                onClicked: {
                    AppProcess.setAffinity(root.picked);
                    root.page = "home";
                }
            }
        }
    }

    // ── Confirmar: terminar o forzar ────────────────────────────────────
    PanelPage {
        id: confirm

        readonly property bool kill: root.page === "confirmKill"

        visible: root.page === "confirmEnd" || root.page === "confirmKill"
        title: confirm.kill ? "Forzar detención" : "Terminar"
        onBack: root.page = "home"
        bodySpacing: root.ui.px(6)

        Label {
            width: parent.width
            text: (confirm.kill ? "¿Forzar la detención de “" : "¿Terminar “") + root.targetName + "”?"
            color: Theme.glass.content
            font.pixelSize: root.ui.window.fontBody
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }

        Caption {
            text: confirm.kill
                ? "Se cierra en el acto, sin guardar nada. Úsalo si Terminar no funcionó."
                : "Se le pide que se cierre. Lo que no hayas guardado se puede perder."
        }

        Row {
            anchors.right: parent.right
            spacing: root.ui.px(8)
            topPadding: root.ui.px(6)

            ActionButton {
                text: "Cancelar"
                onClicked: root.page = "home"
            }

            ActionButton {
                text: confirm.kill ? "Forzar detención" : "Terminar"
                destructive: true
                onClicked: root.run(() => confirm.kill ? AppProcess.forceStop() : AppProcess.terminate())
            }
        }
    }
}
