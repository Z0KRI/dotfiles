// REPOSITORIO: único archivo que conoce NetworkManager (vía Quickshell.Networking).
// Entrega datos planos (textos, números, objetos simples), nunca objetos de red.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    readonly property var wifiDevice: Networking.devices.values
        .find(device => device.type === DeviceType.Wifi) ?? null

    readonly property bool hasWifi: root.wifiDevice !== null

    readonly property bool wiredConnected: Networking.devices.values
        .some(device => device.type === DeviceType.Wired && device.connected)

    // Hay tarjeta de cable. Las veth son los cables de mentira de Docker.
    readonly property bool hasWired: Networking.devices.values
        .some(device => device.type === DeviceType.Wired && !device.name.startsWith("veth"))

    readonly property bool wifiEnabled: Networking.wifiEnabled

    // ── por dónde sale el internet ───────────────────────────────
    //
    // Con cable y Wi-Fi a la vez, el sistema usa uno: el de la conexión
    // principal de NetworkManager. Quickshell no la expone, así que se lee de
    // D-Bus: gdbus avisa que algo cambió y busctl lee cómo quedó.

    // "wired", "wifi", "other" (un módem, un puente…) o "" (nada conectado).
    property string internetVia: ""
    // Falso si hay conexión pero no se llega a internet.
    property bool internetReached: true
    // Ya se leyó la primera vez.
    property bool internetKnown: false

    Process {
        id: listener

        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.NetworkManager",
                  "--object-path", "/org/freedesktop/NetworkManager"]
        // Cualquier línea vale, también las que imprime al empezar (de ahí
        // sale la primera lectura) o si NetworkManager se reinicia.
        stdout: SplitParser {
            onRead: settle.restart()
        }
        onExited: revive.start()
    }

    Timer {
        id: revive

        interval: 5000
        onTriggered: listener.running = true
    }

    // Un cambio de red llega en varios avisos seguidos: se lee una vez.
    Timer {
        id: settle

        interval: 150
        onTriggered: {
            if (primary.running)
                settle.restart();
            else
                primary.running = true;
        }
    }

    Process {
        id: primary

        command: ["busctl", "--system", "get-property", "org.freedesktop.NetworkManager",
                  "/org/freedesktop/NetworkManager", "org.freedesktop.NetworkManager",
                  "PrimaryConnectionType", "Connectivity"]
        // Dos líneas: s "802-3-ethernet" y u 4.
        stdout: StdioCollector {
            onStreamFinished: {
                const type = this.text.match(/^s "(.*)"$/m)?.[1] ?? "";
                const reach = parseInt(this.text.match(/^u (\d+)$/m)?.[1] ?? "0");
                root.internetVia = type === "802-3-ethernet" ? "wired"
                    : type === "802-11-wireless" ? "wifi"
                    : type !== "" ? "other" : "";
                // 1 ninguna, 2 portal (hotel, café), 3 limitada, 4 completa.
                // 0 es que no lo sabe: no se da por mala.
                root.internetReached = reach === 0 || reach === 4;
                root.internetKnown = true;
            }
        }
    }

    readonly property var networks: root.wifiDevice
        ? root.wifiDevice.networks.values.map(network => ({
            name: network.name,
            strength: network.signalStrength,
            connected: network.connected,
            known: network.known,
            busy: network.stateChanging,
            open: network.security === WifiSecurityType.Open
                  || network.security === WifiSecurityType.Owe,
            security: root.securityName(network.security),
            enterprise: root.isEnterprise(network.security)
        }))
        : []

    function setWifiEnabled(on): void {
        Networking.wifiEnabled = on;
    }

    // Mientras está encendido, NetworkManager mantiene la lista al día.
    function setScanning(on): void {
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = on;
    }

    function connectTo(name): void {
        const network = root.find(name);
        if (network)
            network.connect();
    }

    function disconnectFrom(name): void {
        const network = root.find(name);
        if (network)
            network.disconnect();
    }

    // El nombre del tipo de seguridad, como lo dice macOS. Si tu versión de
    // Quickshell no conoce alguno de estos tipos, ese renglón vale
    // `undefined`, no coincide con nada y sale "" (nadie truena).
    function securityName(type) {
        const names = [
            [WifiSecurityType.Sae, "WPA3 Personal"],
            [WifiSecurityType.Wpa3SuiteB192, "WPA3 Empresarial"],
            [WifiSecurityType.Wpa2Psk, "WPA2 Personal"],
            [WifiSecurityType.Wpa2Eap, "WPA2 Empresarial"],
            [WifiSecurityType.WpaPsk, "WPA Personal"],
            [WifiSecurityType.WpaEap, "WPA Empresarial"],
            [WifiSecurityType.StaticWep, "WEP"],
            [WifiSecurityType.DynamicWep, "WEP"],
            [WifiSecurityType.Leap, "LEAP"]
        ];
        return names.find(entry => entry[0] !== undefined && entry[0] === type)?.[1] ?? "";
    }

    // Las redes de empresa piden usuario y certificados, no solo contraseña.
    function isEnterprise(type) {
        return [WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap,
                WifiSecurityType.DynamicWep, WifiSecurityType.Leap]
            .some(kind => kind !== undefined && kind === type);
    }

    function find(name) {
        return root.wifiDevice?.networks.values.find(n => n.name === name) ?? null;
    }
}