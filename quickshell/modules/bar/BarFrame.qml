// El marco de UNA pantalla: qué va en cada pestaña, qué cajón está abierto
// y qué lleva cada uno. La figura, sus animaciones y el ratón los pone el
// template (FrameWindow); aquí se decide el contenido.
//
//   pestaña izquierda   logo de Arch (menú del sistema) · app activa
//   pestaña derecha     batería · red · Spotlight · Centro de control · reloj ·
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
import qs.domain.clipboard
import qs.domain.desktop
import qs.domain.island
import qs.domain.notifications
import qs.domain.power
import qs.domain.settings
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
    // Uno a la vez: "", "system", "app", "control" o "battery". Abrir otro cierra el
    // que estaba; si los dos son de la derecha, el cajón no se cierra: cambia
    // de forma hacia el nuevo.
    property string drawer: ""

    // El último de la derecha. Mientras el cajón se cierra, se sigue
    // dibujando el que estaba (igual que `drawn` en la isla).
    property string rightShown: ""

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
    // Wi-Fi y al de los AirPods, su página; al del Centro de control,
    // cualquier otra.
    function controlOwns(page): bool {
        if (page === "wifi" || page === "airpods")
            return root.controlShowing === page;
        return root.controlShowing !== ""
            && root.controlShowing !== "wifi"
            && root.controlShowing !== "airpods";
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

        if (root.controlShowing !== "") {
            if (page === "airpods")
                rightLoader.item.openAirPods("home");
            else
                rightLoader.item.page = page;
        }

        root.drawer = "control";
    }

    // Los de la derecha: salen de la pestaña, del mismo lado que las
    // notificaciones.
    readonly property var rightDrawers: ["control", "battery"]

    function isRight(name): bool {
        return root.rightDrawers.indexOf(name) >= 0;
    }

    // OJO: dentro de onDrawerChanged se pregunta con isRight(root.drawer) y
    // no leyendo una propiedad que dependa de `drawer`. Al cambiar `drawer`,
    // el manejador puede correr ANTES de que esa propiedad se recalcule, y
    // leería el valor viejo (así se rompieron todos los menús de la derecha).

    // El Centro de control y la batería salen del mismo lado que las
    // notificaciones: uno a la vez, para no encimarse.
    onDrawerChanged: {
        // La tira de uso de IA (modules/usage) vive en el mismo borde: se
        // guarda mientras hay un cajón de la derecha abierto en este monitor.
        FramePanels.setRightDrawer(root.screen.name, root.isRight(root.drawer) ? root.drawer : "");

        if (root.isRight(root.drawer)) {
            root.rightShown = root.drawer;
            if (NotificationCenter.isOpenOn(root.screen.name))
                NotificationCenter.close();
        }

        // El impulso al interactuar (domain/power/Boost). Los cajones de la
        // barra son estado de este módulo, así que se pide aquí; y al final,
        // para que nada de eso pueda estorbar a lo de arriba.
        Boost.request(root.drawer !== "" ? "open" : "close");
    }

    // El cursor sobre la barra avisa de que viene un clic: se pide la
    // potencia antes. Los 80 ms descartan a quien solo cruza por arriba
    // camino de otra cosa.
    onBarHoveredChanged: {
        if (root.barHovered && Boost.live)
            warmUp.restart();
        else
            warmUp.stop();
    }

    property Timer _warmUp: Timer {
        id: warmUp

        interval: 80
        onTriggered: Boost.request("warm")
    }

    notificationsOpen: NotificationCenter.isOpenOn(root.screen.name)

    onNotificationsOpenChanged: {
        if (root.notificationsOpen && root.isRight(root.drawer))
            root.drawer = "";
    }

    onDismissed: root.drawer = ""

    // El menú de la app cuelga de la pestaña izquierda, como los de la
    // derecha (con el mismo vidrio).
    leftPanelOpen: root.drawer === "app"
    rightPanelOpen: root.isRight(root.drawer)

    // El vidrio del cajón: en vivo con hyprglass, o sobre una foto.
    liveGlass: Glass.live && !Theme.glass.glassPreferPhoto
    sidePanelOpen: root.drawer === "system"

    // Lo que mide cada uno lo dice su contenido.
    leftPanelWidth: leftLoader.item ? leftLoader.item.implicitWidth : 0
    leftPanelHeight: leftLoader.item ? leftLoader.item.implicitHeight : 0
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

        // Red: el ícono de por dónde llega el internet (ver BarStatus). El de
        // Wi-Fi abre el Centro de control en la lista de redes; el de cable,
        // Ajustes › Red, que ahí no hay lista que elegir.
        BarItem {
            readonly property bool wifi: BarStatus.networkKind === "wifi"

            visible: BarStatus.showNetwork
            active: wifi && root.controlOwns("wifi")
            onClicked: {
                if (wifi)
                    root.toggleControl("wifi");
                else
                    SettingsControl.open("network");
            }

            Icon {
                icon: BarStatus.networkKind === "wifi" ? Theme.systemIcons.wifi[BarStatus.wifiLevel]
                    : BarStatus.networkKind === "wired" ? Theme.systemIcons.ethernet
                    : Theme.systemIcons.globe
                opacity: BarStatus.networkDimmed ? 0.4 : 1
                size: root.sfIconSize
                color: root.iconColor
                font.family: Theme.font.icon
            }
        }

        // AirPods: solo mientras están conectados. Abre su panel del Centro de
        // control (ver BarStatus.airpodsPage). Se puede ocultar en Ajustes ›
        // Barra de menús.
        BarItem {
            visible: BarStatus.showAirPods
            active: root.controlOwns(BarStatus.airpodsPage)
            onClicked: root.toggleControl(BarStatus.airpodsPage)

            Icon {
                icon: Theme.systemIcons.airpodsPro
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

        // Reloj: fecha corta y hora. Al hacer clic, el centro de
        // notificaciones, como en macOS (el calendario va dentro, como
        // widget). Ya no hay campana.
        BarItem {
            visible: BarVisibility.showClock
            active: root.notificationsOpen
            onClicked: NotificationCenter.toggle(root.screen.name)

            Label {
                text: Clock.label
                color: root.iconColor
                font.pixelSize: root.textSize
            }
        }
    }

    // ── Los cajones, solo mientras se ven ─────────────────────────────
    //
    // Igual que antes con los menús: existen mientras están abiertos (y lo
    // que dura cerrarse). Hay un marco por monitor; sin esto serían el Centro
    // de control con sus cinco páginas, el calendario y el menú esperando en
    // memoria en cada pantalla, todo el día.
    leftPanel: Loader {
        id: leftLoader

        active: root.leftPanelPresent
        sourceComponent: appMenu
    }

    rightPanel: Loader {
        id: rightLoader

        active: root.rightPanelPresent && root.rightShown !== ""
        sourceComponent: ({ battery: batteryMenu })[root.rightShown] ?? controlCenter
    }

    sidePanel: Loader {
        id: sideLoader

        active: root.sidePanelPresent
        sourceComponent: systemMenu
    }

    // Las notificaciones también existen solo mientras se ven. Lo que miden
    // le dice al marco qué parte recibe el ratón.
    notificationsHeight: notificationLoader.item ? notificationLoader.item.usedHeight : 0

    // El portapapeles sale de la esquina de abajo a la derecha, justo debajo
    // de las notificaciones. Si está abierto en este monitor, ellas no bajan
    // hasta él: se acortan y se desplazan.
    notificationsBottomInset: ClipboardControl.shown && BarVisibility.focusedScreenName === root.screen.name
                              ? root.ui.frame.clipboardHeight + root.ui.px(12)
                              : 0

    notificationPanel: Loader {
        id: notificationLoader

        anchors.fill: parent
        active: root.notificationsPresent

        sourceComponent: NotificationPanel {
            // El vidrio: el mismo que los cajones.
            liveGlass: root.liveGlass
            glassSource: root.glassBackdrop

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
