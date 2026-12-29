pragma Singleton

// CASO DE USO: los íconos de estado de la barra, junto a la fecha (batería y
// red), como los de la barra de menús de macOS.
//
// Reglas:
//   - Batería: solo si esta computadora tiene una. En el escritorio no sale;
//     en la laptop sí. Son los mismos dotfiles en las dos.
//   - Y solo si la quieres ver: se puede quitar en Ajustes › Barra de menús.
//     Sin ícono, tampoco hay porcentaje.
//   - Batería en el cargador: el rayo, aunque ya esté llena (en macOS también
//     se ve enchufada al 100 %).
//   - Batería crítica (10 % o menos, sin cargador): se pinta de rojo.
//   - El porcentaje junto al ícono es opcional (Ajustes › Barra de menús).
//   - Red: UN ícono, el de por dónde te llega el internet: el conector con
//     cable, las ondas con Wi-Fi. Con los dos conectados, el que se usa.
//   - Sin conexión se queda el último que usabas, atenuado: si se cae el
//     cable, el problema es el cable, no que el Wi-Fi esté apagado. El Wi-Fi
//     tachado solo sale si lo que usabas era el Wi-Fi y lo apagaste.
//   - Conectado pero sin llegar a internet: el cable atenuado, y las ondas
//     con "!".
//
// No importa el tema: aquí se decide QUÉ mostrar (el nivel, si va rojo).
// Qué glifo le toca a cada cosa lo decide la barra con Theme.

import QtQuick
import Quickshell
import qs.data.network
import qs.data.system
import qs.domain.power
import qs.domain.network
import qs.domain.airpods

Singleton {
    id: root

    // ── batería ───────────────────────────────────────────────────

    // Esta computadora tiene batería (aunque no la quieras ver).
    readonly property bool hasBattery: Battery.present
    readonly property bool showBattery: Battery.present && PreferencesRepository.barShowBattery

    // De 0 a 1, y el rayo si está en el cargador.
    readonly property real batteryLevel: Math.max(0, Battery.level)
    readonly property bool batteryCharging: Battery.charging || Battery.plugged

    readonly property bool batteryCritical: Battery.present
                                            && !Battery.plugged
                                            && Battery.level <= 0.1

    readonly property bool batteryEnabled: PreferencesRepository.barShowBattery
    readonly property bool showBatteryPercent: PreferencesRepository.barShowBatteryPercent

    function setShowBattery(on): void {
        PreferencesRepository.barShowBattery = on;
    }
    readonly property string batteryLabel: Battery.percent >= 0 ? Battery.percent + " %" : ""

    function setShowBatteryPercent(on): void {
        PreferencesRepository.barShowBatteryPercent = on;
    }

    // ── red ───────────────────────────────────────────────────────

    // Hasta la primera lectura no se enseña nada: mejor que un ícono falso
    // que cambia al instante.
    readonly property bool showNetwork: root.hasNetwork && NetworkRepository.internetKnown
                                        && PreferencesRepository.barShowWifi

    // Hay con qué conectarse (aunque el ícono esté apagado en Ajustes).
    readonly property bool hasNetwork: WifiControl.available || NetworkRepository.hasWired
    // La preferencia se sigue llamando barShowWifi, de cuando el ícono era solo
    // el del Wi-Fi: así nadie pierde lo que eligió.
    readonly property bool networkEnabled: PreferencesRepository.barShowWifi

    // Lo último por donde hubo internet ("" si nada desde que encendiste).
    property string lastVia: ""

    readonly property string via: NetworkRepository.internetVia
    onViaChanged: {
        if (root.via !== "")
            root.lastVia = root.via;
    }

    // De qué es el ícono: "wired", "wifi" u "other". Si no ha habido internet
    // desde que encendiste, lo más probable: el Wi-Fi si está encendido.
    readonly property string networkKind: root.via || root.lastVia
        || (WifiControl.available && (WifiControl.powered || !NetworkRepository.hasWired) ? "wifi" : "wired")

    // La llave del ícono de Wi-Fi: "high", "medium", "low", "none", "off" o
    // "alert" (Theme.systemIcons.wifi).
    readonly property string wifiLevel: root.via === "wifi" && !NetworkRepository.internetReached
        ? "alert" : WifiControl.level

    // Atenuado = por aquí no hay internet. El tachado y el "!" ya lo dicen
    // solos.
    readonly property bool networkDimmed: root.networkKind === "wifi" ? root.wifiLevel === "none"
        : root.via === "" || !NetworkRepository.internetReached

    function setShowNetwork(on): void {
        PreferencesRepository.barShowWifi = on;
    }

    // AirPods: el ícono solo mientras están conectados (y si no lo apagaste
    // en Ajustes › Barra de menús).
    readonly property bool showAirPods: AirPods.connected && PreferencesRepository.barShowAirPods
    readonly property bool airpodsEnabled: PreferencesRepository.barShowAirPods

    // Adónde lleva tocarlo: su panel del Centro de control (ruido, batería,
    // conversación). Ese panel es de LibrePods: sin él no existe, y se abre
    // el inicio (si no, el panel se regresaría solo y el segundo clic ya no
    // cerraría el Centro de control).
    readonly property string airpodsPage: AirPods.controllable ? "airpods" : "home"

    function setShowAirPods(on): void {
        PreferencesRepository.barShowAirPods = on;
    }
}
