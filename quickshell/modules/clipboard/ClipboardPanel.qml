// Lo que va dentro del panel del portapapeles (la esquina de abajo a la
// derecha). La forma de mostrar las cosas es la del portapapeles de macOS
// Tahoe; el cajón de vidrio es el de siempre.
//
//   ┌────────────────────────────────────────────┐
//   │ (📋 Portapapeles                  )  (⋯)   │  buscador + menú
//   │────────────────────────────────────────────│
//   │ [📄] git push -u origin main         (⧉)   │
//   │  ⌨  Comando · Copiado 10:07                │  una fila por entrada,
//   │ [🖼] Imagen PNG                             │  lo más nuevo arriba
//   │  🦊 1280 × 720 · 84 KiB · Copiado 9:58      │
//   └────────────────────────────────────────────┘
//
// Cada fila: qué es (o la miniatura) con la insignia de la app de la que
// vino, el texto, "Tipo · Copiado hh:mm" y el botón de copiar. El clic
// derecho abre el menú de esa fila (Pegar, Copiar, Abrir en el navegador,
// Mostrar en la carpeta, Enviar con Taildrop, Eliminar: según qué sea).
// El ⋯ tiene lo de todo el historial: pausar, borrar y Ajustes.
//
// Teclas:
//   ↑ ↓            moverse
//   Enter          pegar en la ventana donde estabas (o solo copiar, según
//                  Ajustes › Spotlight › Portapapeles)
//   Ctrl + Enter   solo copiar
//   Shift + Supr   borrar esa entrada
//   Esc            cierra el menú; si no hay, borra lo escrito; con el
//                  campo vacío, cierra el panel
//
// Ratón: un clic elige, doble clic pega, clic derecho abre el menú.

import QtQuick
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.domain.clipboard
import qs.domain.settings

Item {
    id: root

    // Las medidas para la pantalla en la que está (ver Metrics.qml).
    readonly property Metrics ui: Theme.metrics(Screen.width)

    property string query: ""

    readonly property var entries: SearchClipboard.find(root.query, 200)
    readonly property var current: root.entries[list.currentIndex] ?? null

    // La fila del menú del clic derecho. Se guarda al abrirlo: si la lista
    // cambia mientras el menú está abierto, el menú sigue hablando de ella.
    property var menuItem: null

    // "¿Borrar todo el historial?" a la vista.
    property bool askingClear: false

    signal dismissed()

    readonly property int inset: root.ui.frame.inset

    // Lo que dice el panel cuando no hay filas.
    readonly property string notice: {
        if (!SearchClipboard.available)
            return "cliphist no está instalado.\nInstálalo con ./install.sh.";
        if (!SearchClipboard.loaded)
            return "";
        if (SearchClipboard.empty)
            return SearchClipboard.recording
                ? "El portapapeles está vacío.\nLo que copies aparece aquí."
                : "El historial está en pausa.";
        return root.entries.length === 0 ? "Nada coincide." : "";
    }

    // Primero se cierra (el teclado vuelve a tu ventana) y después se pega:
    // ClipboardRepository espera un momento antes de mandar Ctrl + V.
    function choose(item, copyOnly): void {
        if (!item)
            return;

        root.dismissed();
        SearchClipboard.choose(item, copyOnly);
    }

    function move(delta): void {
        menu.close();
        if (list.count === 0)
            return;
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + delta));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    // ── menús ──

    function showRowMenu(item, x, y): void {
        root.menuItem = item;
        menu.popup(x, y, SearchClipboard.actionsFor(item));
    }

    function showMoreMenu(): void {
        root.menuItem = null;
        const corner = more.mapToItem(root, more.width, more.height + root.ui.px(4));
        menu.popup(corner.x - root.ui.px(212), corner.y, [
            SearchClipboard.recording
                ? { id: "pause", text: "Pausar historial", icon: "pause" }
                : { id: "resume", text: "Reanudar historial", icon: "pause" },
            { id: "clear", text: "Borrar historial…", icon: "remove" },
            "-",
            { id: "settings", text: "Ajustes del portapapeles…", icon: "settings" }
        ]);
    }

    function runOption(option): void {
        switch (option.id) {
        case "pause":
            SearchClipboard.setRecording(false);
            return;
        case "resume":
            SearchClipboard.setRecording(true);
            return;
        case "clear":
            root.askingClear = true;
            return;
        case "settings":
            root.dismissed();
            SettingsControl.open("spotlight");
            return;
        }

        // Lo demás es de una fila.
        if (option.closes)
            root.dismissed();
        SearchClipboard.run(root.menuItem, option.id);
        search.focusInput();
    }

    // ── Arriba: el buscador y el ⋯ ──
    Item {
        id: header

        x: root.inset
        y: root.inset
        width: parent.width - root.inset * 2
        height: root.ui.px(34)

        SearchField {
            id: search

            anchors.left: parent.left
            anchors.right: more.left
            anchors.rightMargin: root.ui.px(8)
            height: parent.height
            implicitHeight: parent.height

            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.08)
            padding: root.ui.px(12)
            fontSize: root.ui.text(13)
            contentColor: Theme.glass.content
            // El portapapeles en vez de la lupa: así se ve que este buscador
            // es del historial, como el modo Portapapeles de Spotlight.
            glyph: Theme.systemIcons.clipboard.panel
            placeholder: "Portapapeles"

            onSearched: value => root.query = value
            onNavigated: delta => root.move(delta)
            onAccepted: {
                menu.close();
                root.choose(root.current, false);
            }
            onAlternateAccepted: {
                menu.close();
                root.choose(root.current, true);
            }
            onRemoveRequested: SearchClipboard.remove(root.current)

            onDismissed: {
                if (menu.open)
                    menu.close();
                else if (root.askingClear)
                    root.askingClear = false;
                else if (search.text !== "")
                    search.clear();
                else
                    root.dismissed();
            }
        }

        GlassCircleButton {
            id: more

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: root.ui.px(30)
            height: root.ui.px(30)
            icon: Theme.systemIcons.more
            iconSize: root.ui.px(14)
            onClicked: root.showMoreMenu()
        }
    }

    // La raya debajo del buscador, de orilla a orilla como en macOS.
    Rectangle {
        id: rule

        anchors.top: header.bottom
        anchors.topMargin: root.ui.px(10)
        width: parent.width
        height: 1
        color: Theme.glass.border
    }

    // ── Avisos: borrar todo y la pausa ──
    Column {
        id: banners

        x: root.inset
        anchors.top: rule.bottom
        anchors.topMargin: banners.visibleChildren.length > 0 ? root.ui.px(8) : 0
        width: parent.width - root.inset * 2
        spacing: root.ui.px(6)

        // Borrar todo no tiene vuelta atrás: se pregunta aquí mismo.
        ClipboardBanner {
            visible: root.askingClear
            text: "¿Borrar todo el historial?"
            actionText: "Borrar"
            warning: true
            onCancelled: root.askingClear = false
            onConfirmed: {
                root.askingClear = false;
                SearchClipboard.clear();
            }
        }

        ClipboardBanner {
            visible: !SearchClipboard.recording && !root.askingClear
            glyph: Theme.systemIcons.clipboard.pause
            text: "Historial en pausa"
            actionText: "Reanudar"
            cancellable: false
            onConfirmed: SearchClipboard.setRecording(true)
        }
    }

    // ── El historial ──
    ListView {
        id: list

        x: root.ui.px(8)
        anchors.top: banners.bottom
        anchors.topMargin: root.ui.px(8)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.inset
        width: parent.width - root.ui.px(16)

        clip: true
        spacing: root.ui.px(2)
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false

        model: root.entries

        // Lista nueva (escribiste, se borró una, copiaste algo): la selección
        // vuelve arriba, donde está lo más nuevo.
        onModelChanged: list.currentIndex = 0

        delegate: ClipboardRow {
            id: row

            required property var modelData
            required property int index

            item: row.modelData
            width: ListView.view.width
            selected: row.ListView.isCurrentItem

            onPicked: {
                list.currentIndex = row.index;
                search.focusInput();
            }
            onActivated: root.choose(row.modelData, false)
            onCopyRequested: SearchClipboard.choose(row.modelData, true)
            onMenuRequested: (x, y) => {
                const point = row.mapToItem(root, x, y);
                root.showRowMenu(row.modelData, point.x, point.y);
            }
        }
    }

    Label {
        anchors.centerIn: list
        width: list.width - root.ui.px(40)
        visible: root.notice !== ""
        text: root.notice
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        color: Theme.glass.contentMuted
        font.pixelSize: root.ui.text(13)
    }

    // Encima de todo.
    ClipboardMenu {
        id: menu

        anchors.fill: parent
        z: 10
        onTriggered: option => root.runOption(option)
    }

    Component.onCompleted: search.focusInput()
}
