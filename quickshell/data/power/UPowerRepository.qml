pragma Singleton

// REPOSITORIO: la batería de los periféricos (teclado, mouse, control), vía
// UPower. Es el único archivo que conoce Quickshell.Services.UPower.
//
// ¿Por qué no la saca BlueZ? BlueZ solo sabe la batería de lo que la
// anuncia por Bluetooth (audífonos, algunos mouses). Un teclado Apple la
// reporta por HID, el mismo canal de las teclas; el kernel la convierte en
// /sys/class/power_supply/hid-<MAC>-battery y UPower la publica. Por eso el
// `nativePath` de esos dispositivos lleva la MAC adentro: así se emparejan con
// la lista de Bluetooth.
//
// También la batería de ESTA computadora, si la tiene. Sale aparte de la lista
// de periféricos porque no es lo mismo: un periférico va y viene, la de la
// laptop está siempre.

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var peripherals: UPower.devices.values
        .filter(device => device.ready && !device.isLaptopBattery && !device.powerSupply)
        .map(device => ({
            path: device.nativePath,
            model: device.model,
            percent: device.percentage,     // de 0 a 1
            charging: device.state === UPowerDeviceState.Charging
                      || device.state === UPowerDeviceState.PendingCharge
        }));

    // ── la batería de esta computadora ────────────────────────────
    //
    // Se pide primero a `displayDevice`, que es el agregado que calcula UPower:
    // una laptop con dos baterías sale como una sola, con el porcentaje ya
    // combinado. Ese dispositivo NO aparece en `devices` —es un cálculo, no un
    // aparato— y por eso el filtro de arriba nunca lo ve.
    //
    // Si no está listo, se busca a mano. UPower publica el agregado un instante
    // después de las baterías reales, y en un arranque frío la isla alcanza a
    // preguntar antes.
    //
    // En una computadora de escritorio esto queda en null, y de ahí sale
    // `Battery.present`: los mismos dotfiles en las dos máquinas, sin avisos
    // de batería donde no hay batería.
    readonly property var laptop: {
        const display = UPower.displayDevice;

        if (display && display.ready && display.isPresent)
            return display;

        return UPower.devices.values.find(device => device.ready && device.isLaptopBattery) ?? null;
    }

    readonly property bool hasLaptop: root.laptop !== null

    // De 0 a 1, como la de los periféricos. -1 cuando no hay batería.
    readonly property real laptopLevel: root.laptop ? root.laptop.percentage : -1

    readonly property bool laptopCharging: root.laptop !== null
        && (root.laptop.state === UPowerDeviceState.Charging
            || root.laptop.state === UPowerDeviceState.PendingCharge)

    readonly property bool laptopFull: root.laptop !== null
        && root.laptop.state === UPowerDeviceState.FullyCharged

    // Segundos que faltan para vaciarse o para llenarse. 0 = UPower todavía no
    // lo sabe (necesita un rato de medición para estimarlo).
    readonly property real laptopTimeToEmpty: root.laptop ? root.laptop.timeToEmpty : 0
    readonly property real laptopTimeToFull: root.laptop ? root.laptop.timeToFull : 0

    // ¿Está enchufada? Lo dice UPower del SISTEMA, no de la batería, y por eso
    // se lee aquí y no en `laptop`: enchufada al 100 % el estado de la batería
    // es "FullyCharged" y ya no dice "Charging", pero el cargador sigue puesto.
    readonly property bool plugged: !UPower.onBattery

    // La batería del dispositivo con esta MAC, o null si UPower no la sabe.
    function forAddress(address) {
        const mac = String(address || "").toLowerCase();
        if (mac === "")
            return null;
        return root.peripherals.find(device => String(device.path).toLowerCase().indexOf(mac) >= 0) ?? null;
    }
}