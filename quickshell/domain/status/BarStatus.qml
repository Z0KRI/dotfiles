pragma Singleton

// CASO DE USO: los íconos de estado de la barra, junto a la fecha (batería y
// Wi-Fi), como los de la barra de menús de macOS.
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
//   - Wi-Fi: se ve mientras esté encendido. Apagado, solo si no hay cable:
//     con Ethernet no hace falta, y sin nada conectado el ícono tachado
//     avisa que estás sin red, como en macOS.
//   - Sin tarjeta de Wi-Fi no hay nada que enseñar.
//
// No importa el tema: aquí se decide QUÉ mostrar (el nivel, si va rojo).
// Qué glifo le toca a cada cosa lo decide la barra con Theme.

import QtQuick
import Quickshell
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

    // ── Wi-Fi ─────────────────────────────────────────────────────

    readonly property bool showWifi: WifiControl.available
                                     && PreferencesRepository.barShowWifi
                                     && (WifiControl.powered || !WifiControl.wired)

    // Hay tarjeta de Wi-Fi (aunque el ícono esté apagado en Ajustes).
    readonly property bool hasWifi: WifiControl.available
    readonly property bool wifiEnabled: PreferencesRepository.barShowWifi

    function setShowWifi(on): void {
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

    // La llave del ícono: "high", "medium", "low", "none" u "off"
    // (Theme.systemIcons.wifi).
    readonly property string wifiLevel: WifiControl.level
}
