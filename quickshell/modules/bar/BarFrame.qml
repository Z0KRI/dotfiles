// El marco de UNA pantalla: qué va en cada pestaña, qué cajón está abierto
// y qué lleva cada uno. La figura, sus animaciones y el ratón los pone el
// template (FrameWindow); aquí se decide el contenido.
//
//   pestaña izquierda   logo de Arch (menú del sistema) · app activa
//   pestaña derecha     batería · Wi-Fi · Spotlight · Centro de control · reloj ·
//                       notificaciones
//   cajón derecho       Centro de control, calendario o batería, desde la pestaña
//   cajón izquierdo     menú del sistema, desde el borde, a media pantalla
//   panel lateral       notificaciones: el borde derecho, de arriba abajo
//   arriba al centro    la zona para soltar archivos de Taildrop (abre la isla)

import QtQuick
import Quickshell
import qs.core.theme
import qs.core.components.atoms
import qs.core.components.molecules
import qs.core.components.templates
import qs.domain.launcher
import qs.domain.desktop
import qs.domain.island
import qs.domain.notifications
import qs.domain.status
import qs.domain.taildrop
import qs.domain.time

FrameWindow {
    id: root

    framed: BarVisibility.framed(root.screen)
    autoHide: BarVisibility.autoHide(root.screen)
    aboveFullscreen: BarVisibility.aboveFullscreen(root.screen)
    solid: BarVisibility.solid(root.screen)

    // ── El hueco de la isla ───────────────────────────────────────────
    //
    // La isla cuelga del marco, en su propia ventana. En pantalla completa
    // el marco sube a la capa overlay y le queda en la misma capa; restarle
    // su hueco es lo que hace que el ratón le llegue sin depender de quién
    // quede encima.
    //
    // Solo en la pantalla donde la isla se está dibujando: hay un marco por
    // monitor y un solo rectángulo.
    readonly property bool islandHere: IslandState.open
        && IslandState.screenName === root.screen.name

    cutout: root.islandHere ? IslandState.bodyRect : Qt.rect(0, 0, 0, 0)

    // ── Los cajones ───────────────────────────────────────────────────
    //
    // Uno a la vez: "", "system", "app", "control", "clock" o "battery". Abrir otro cierra el
    // que estaba; si los dos son de la derecha, el cajón no se cierra: cambia
    // de forma hacia el nuevo.
    property string drawer: ""

    // El último de la derecha. Mientras el cajón se cierra, se sigue
    // dibujando el que estaba (igual que `drawn` en la isla).
    property string rightShown: ""

    // Lo mismo para el cajón lateral: el menú de Arch ("system") o el de la
    // app activa ("app"). Sin esto, al cerrarse el de la app se vería el de
    // Arch mientras el cajón se esconde.
    property string sideShown: "system"

    function isSide(name): bool {
        return name === "system" || name === "app";
    }

    function toggle(name): void {
        root.drawer = root.drawer === name ? "" : name;
    }

    // El Centro de control se abre en una página: el inicio desde su ícono,
    // la lista de redes desde el de Wi-Fi.
    property string controlPage: "home"

    // La página que se está viendo, si el Centro de control está abierto.
    readonly property string controlShowing: root.drawer === "control" && rightLoader.item
        ? (rightLoader.item.page ?? "")
        : ""

    // ¿El Centro de control está abierto en lo que le toca a ese botón? Al de
    // Wi-Fi, su página; al del Centro de control, cualquier otra.
    function controlOwns(page): bool {
        if (page === "wifi")
            return root.controlShowing === "wifi";
        return root.controlShowing !== "" && root.controlShowing !== "wifi";
    }

    // Tocar el botón que lo tiene abierto lo cierra. Tocar el otro con el
    // panel abierto no lo cierra: cambia de página, sin volver a crecer el
    // cajón.
    function toggleControl(page): void {
        if (root.controlOwns(page)) {
            root.drawer = "";
            return;
        }

        root.controlPage = page;

        if (root.controlShowing !== "")
            rightLoader.item.page = page;

        root.drawer = "control";
    }

    // Los de la derecha: salen de la pestaña, del mismo lado que las
    // notificaciones.
    readonly property var rightDrawers: ["control", "clock", "battery"]

    function isRight(name): bool {
        return root.rightDrawers.indexOf(name) >= 0;
    }

    // OJO: dentro de onDrawerChanged se pregunta con isRight(root.drawer) y
    // no leyendo una propiedad que dependa de `drawer`. Al cambiar `drawer`,
    // el manejador puede correr ANTES de que esa propiedad se recalcule, y
    // leería el valor viejo (así se rompieron todos los menús de la derecha).

    // El Centro de control, el calendario y la batería salen del mismo lado
    // que las notificaciones, y la pestaña se disuelve en el panel: uno a la vez.
    onDrawerChanged: {
        if (root.isSide(root.drawer))
            root.sideShown = root.drawer;

        if (root.isRight(root.drawer)) {
            root.rightShown = root.drawer;
            if (NotificationCenter.isOpenOn(root.screen.name))
                NotificationCenter.close();
        }
    }

    notificationsOpen: NotificationCenter.isOpenOn(root.screen.name)

    onNotificationsOpenChanged: {
        if (root.notificationsOpen && root.isRight(root.drawer))
            root.drawer = "";
    }

    onDismissed: root.drawer = ""

    rightPanelOpen: root.isRight(root.drawer)

    // El vidrio del cajón: en vivo con hyprglass, o sobre una foto.
    liveGlass: Glass.live && !Theme.glass.glassPreferPhoto
    sidePanelOpen: root.isSide(root.drawer)

    // Lo que mide cada uno lo dice su contenido.
    rightPanelWidth: rightLoader.item ? rightLoader.item.implicitWidth : 0
    rightPanelHeight: rightLoader.item ? rightLoader.item.implicitHeight : 0
    sidePanelWidth: sideLoader.item ? sideLoader.item.implicitWidth : 0
    sidePanelHeight: sideLoader.item ? sideLoader.item.implicitHeight : 0

    // Íconos y texto sobre el negro: blancos en ambos modos.
    readonly property color iconColor: Theme.glass.content
    readonly property int iconSize: root.ui.px(14)
    // Los íconos de estado se miden con la LETRA (text), no con px: así crecen
    // y se encogen con el mismo factor que el porcentaje y la batería dibujada
    // (que también va por letra). Con px, en una laptop de 1366 las cajas se
    // encogen más que el texto y los íconos quedaban chicos junto a la batería.
    readonly property int sfIconSize: root.ui.text(16)
    readonly property int textSize: root.ui.glass.barText

    // ── Pestaña izquierda ─────────────────────────────────────────────
    leftTab: Row {
        spacing: root.ui.glass.padding

        BarItem {
            active: root.drawer === "system"
            onClicked: root.toggle("system")

            Icon {
                icon: Theme.systemIcons.arch.icon
                ink: root.ui.archInk
                color: root.iconColor
                font.family: Theme.systemIcons.arch.family
            }
        }

        // App activa de ESTE monitor, con morphing al cambiar. La pestaña
        // se estira y se encoge con el nombre. Se puede ocultar en Ajustes ›
        // Barra de menús. Al tocarla, su menú (AppMenu): las opciones del
        // Monitor del sistema sobre su proceso. Sin ventana no hay menú.
        BarItem {
            visible: BarVisibility.showActiveApp
            interactive: !ActiveWindow.isEmpty(root.screen)
            active: root.drawer === "app"
            onClicked: root.toggle("app")

            MorphLabel {
                text: ActiveWindow.nameFor(root.screen)
                color: root.iconColor
                pixelSize: root.textSize
                weight: ActiveWindow.isEmpty(root.screen) ? Font.Normal : Font.ExtraBold
            }
        }
    }

    // ── Pestaña derecha ───────────────────────────────────────────────
    rightTab: Row {
        spacing: root.ui.glass.padding

        // Batería: solo en una computadora que tenga (ver BarStatus). Al
        // tocarla, su menú: fuente de energía, modo de energía, apps que
        // gastan mucho y Ajustes de batería, como en macOS.
        BarItem {
            visible: BarStatus.showBattery
            active: root.drawer === "battery"
            onClicked: root.toggle("battery")

            Label {
                visible: BarStatus.showBatteryPercent
                anchors.verticalCenter: parent.verticalCenter
                text: BarStatus.batteryLabel
                color: root.iconColor
                font.pixelSize: root.textSize
            }

            // Batería DIBUJADA (la misma de la isla), no un glifo: se llena de
            // verdad y cambia de color por estado (verde cargando, ámbar con
            // poca, rojo al límite). Como macOS.
            BatteryMeter {
                anchors.verticalCenter: parent.verticalCenter
                level: BarStatus.batteryLevel
                tint: Theme.batteryTint(BarStatus.batteryLevel, BarStatus.batteryCharging, false)
                fontSize: root.textSize
            }
        }

        // Wi-Fi: abre el Centro de control directo en la lista de redes.
        BarItem {
            visible: BarStatus.showWifi
            active: root.controlOwns("wifi")
            onClicked: root.toggleControl("wifi")

            Icon {
                icon: Theme.systemIcons.wifi[BarStatus.wifiLevel]
                size: root.sfIconSize
                color: root.iconColor
                font.family: Theme.font.icon
            }
        }

        // Spotlight. Se puede ocultar en Ajustes › Barra de menús (el atajo
        // sigue funcionando).
        BarItem {
            visible: BarVisibility.showSpotlight
            active: LauncherControl.shown
            onClicked: LauncherControl.toggle()

            Icon {
                icon: Theme.systemIcons.search
                size: root.sfIconSize
                color: root.iconColor
                font.family: Theme.font.icon
            }
        }

        // Resaltado mientras el Centro de control está abierto en cualquier
        // página que no sea la de Wi-Fi (esa la marca su propio ícono).
        BarItem {
            active: root.controlOwns("home")
            onClicked: root.toggleControl("home")

            Icon {
                icon: Theme.systemIcons.controlCenter
                size: root.sfIconSize
                color: root.iconColor
                font.family: Theme.font.icon
            }
        }

        // Reloj: fecha corta y hora. Al hacer clic, calendario.
        BarItem {
            visible: BarVisibility.showClock
            active: root.drawer === "clock"
            onClicked: root.toggle("clock")

            Label {
                text: Clock.label
                color: root.iconColor
                font.pixelSize: root.textSize
            }
        }

        // Notificaciones. El punto azul: llegó algo desde la última vez que
        // abriste el panel.
        BarItem {
            visible: BarVisibility.showNotifications
            active: root.notificationsOpen
            onClicked: NotificationCenter.toggle(root.screen.name)

            Icon {
                icon: Theme.systemIcons.bell
                size: root.sfIconSize
                color: root.iconColor
                font.family: Theme.font.icon

                Rectangle {
                    x: parent.width - root.ui.px(3)
                    y: -root.ui.px(2)
                    width: root.ui.px(6)
                    height: root.ui.px(6)
                    radius: root.ui.px(3)
                    color: Theme.colors.accent
                    visible: NotificationCenter.unread
                }
            }
        }
    }

    // ── Los cajones, solo mientras se ven ─────────────────────────────
    //
    // Igual que antes con los menús: existen mientras están abiertos (y lo
    // que dura cerrarse). Hay un marco por monitor; sin esto serían el Centro
    // de control con sus cinco páginas, el calendario y el menú esperando en
    // memoria en cada pantalla, todo el día.
    rightPanel: Loader {
        id: rightLoader

        active: root.rightPanelPresent && root.rightShown !== ""
        sourceComponent: ({ clock: clockMenu, battery: batteryMenu })[root.rightShown] ?? controlCenter
    }

    sidePanel: Loader {
        id: sideLoader

        active: root.sidePanelPresent
        sourceComponent: root.sideShown === "app" ? appMenu : systemMenu
    }

    // El panel de notificaciones también existe solo mientras se ve.
    notificationPanel: Loader {
        anchors.fill: parent
        active: root.notificationsPresent

        sourceComponent: NotificationPanel {
            // Tocaste una que abrió su app: el panel se va, como en macOS.
            onOpened: NotificationCenter.close()
        }
    }

    // ── Taildrop: arrastrar archivos hacia la isla ────────────────────
    //
    // Como el notch de Boring Notch: acercas archivos al centro de arriba y
    // la isla se abre con tus dispositivos. Hace falta aquí porque casi
    // siempre la isla NO existe (sin ocupante no hay ventana) y no hay nada
    // que sienta el arrastre; el marco, en cambio, siempre está.
    //
    // Solo cuenta lo que la máscara deja pasar: la franja de arriba, sin el
    // hueco de la isla. Por eso basta con que mida lo de la isla abierta: en
    // cuanto la isla aparece, su hueco se resta de aquí y el arrastre pasa a
    // su propia zona (IslandSurface), que sigue la cuenta.
    DropArea {
        x: Math.round((root.width - width) / 2)
        y: 0
        width: root.ui.island.openWidth
        height: root.ui.island.openHeight
        enabled: Taildrop.installed

        onEntered: drag => {
            if (!drag.hasUrls) {
                drag.accepted = false;
                return;
            }
            drag.accept(Qt.CopyAction);
            Taildrop.dragEnter("frame:" + root.screen.name);
        }

        onExited: Taildrop.dragLeave("frame:" + root.screen.name)

        // Soltaste antes de que la isla terminara de bajar: cuenta como
        // soltar en la isla.
        onDropped: drop => {
            drop.accept(Qt.CopyAction);
            Taildrop.drop(Taildrop.pathsFromUrls(drop.urls), null);
        }
    }

    Component {
        id: controlCenter

        ControlCenter {
            open: root.drawer === "control"
            startPage: root.controlPage
            onCloseRequested: root.drawer = ""
        }
    }

    Component {
        id: clockMenu

        ClockMenu {
            open: root.drawer === "clock"
            onCloseRequested: root.drawer = ""
        }
    }

    Component {
        id: batteryMenu

        BatteryMenu {
            open: root.drawer === "battery"
            onCloseRequested: root.drawer = ""
        }
    }

    Component {
        id: appMenu

        AppMenu {
            open: root.drawer === "app"
            address: ActiveWindow.addressFor(root.screen)
            appName: ActiveWindow.nameFor(root.screen)
            onCloseRequested: root.drawer = ""
        }
    }

    Component {
        id: systemMenu

        SystemMenu {
            open: root.drawer === "system"
            onCloseRequested: root.drawer = ""
        }
    }
}
