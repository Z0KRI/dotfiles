pragma Singleton

// El índice de Ajustes: qué secciones hay, en qué grupo de la barra lateral,
// con qué ícono y color, y con qué palabras las encuentra el buscador.
//
// Vive en el módulo y no en domain porque es pura presentación (íconos,
// colores, títulos). Lo único que el resto de tu shell sabe de Ajustes son los
// `id`: SettingsControl.open("wifi").
//
// Agregar una sección es una entrada aquí más una página en pages/.
//
// Las que van DENTRO de otra, como en macOS Acerca de y Actualización de
// software van dentro de General, no salen en la barra lateral: viven en
// `inside` con su `parent`. Mientras ves una, en la barra se marca su padre.
//
// AirPods va y viene, como en macOS: sale arriba de todo mientras están
// conectados. Aun sin ellos, `find` y el buscador la encuentran (su página
// explica cómo conectarlas).
//
// Batería solo existe en una computadora con batería: en el escritorio no
// sale en ningún lado, ni en el buscador. Va después de Red, como en macOS.

import QtQuick
import Quickshell
import qs.core.theme
import qs.domain.airpods
import qs.domain.power

Singleton {
    id: root

    readonly property var airpods: ({
        id: "airpods", title: AirPods.name, tint: "#636366",
        icon: Theme.systemIcons.device.headphones,
        keywords: "airpods beats audifonos cancelacion ruido transparencia adaptativo "
                  + "conversacion bateria estuche librepods"
    })

    readonly property var battery: ({
        id: "battery", title: "Batería", tint: "#30d158",
        icon: Theme.systemIcons.batteryLevel.full,
        keywords: "bateria salud capacidad ciclos carga optimizada bajo consumo energia "
                  + "ahorro uso pantalla laptop cargador"
    })

    // Las de la barra lateral: las fijas, más Batería (tras Red) si hay.
    readonly property var withBattery: !BatteryHealth.present ? root.fixed : root.fixed.map((group, index) => {
        if (index !== 0)
            return group;
        const after = group.findIndex(section => section.id === "network") + 1;
        return group.slice(0, after).concat([root.battery], group.slice(after));
    })

    readonly property var groups: AirPods.connected ? [[root.airpods]].concat(root.withBattery) : root.withBattery

    readonly property var fixed: [
        [
            {
                id: "wifi", title: "Wi-Fi", tint: "#0a84ff",
                icon: Theme.systemIcons.wifi.high,
                keywords: "red internet inalambrica conexion contraseña"
            },
            {
                id: "bluetooth", title: "Bluetooth", tint: "#0a84ff",
                icon: Theme.systemIcons.bluetooth.on,
                keywords: "audifonos dispositivos emparejar codigo pin teclado mouse bocina"
            },
            {
                id: "network", title: "Red", tint: "#0a84ff",
                icon: Theme.systemIcons.globe,
                keywords: "ethernet cable lan servicio ip dhcp router mascara subred dns "
                          + "tcp proxy mtu mac direccion conexion alambrica"
            },
            {
                id: "iphone", title: "iPhone", tint: "#30b94d",
                icon: Theme.systemIcons.device.phone,
                keywords: "telefono celular blueferry mensajes llamadas"
            },
            {
                id: "taildrop", title: "Taildrop", tint: "#0a84ff",
                icon: Theme.systemIcons.taildrop.icon,
                keywords: "airdrop tailscale enviar recibir mandar compartir archivos "
                          + "descargas dispositivos tailnet"
            }
        ],
        [
            {
                id: "notifications", title: "Notificaciones", tint: "#ff3b30",
                icon: Theme.systemIcons.bell,
                keywords: "no molestar foco concentracion avisos apps historial repetidas duplicadas"
            },
            {
                id: "sound", title: "Sonido", tint: "#ff2d55",
                icon: Theme.systemIcons.volume.high,
                keywords: "volumen audio salida entrada microfono bocinas audifonos"
            }
        ],
        [
            {
                id: "general", title: "General", tint: "#8e8e93",
                icon: Theme.systemIcons.settings,
                keywords: "general acerca equipo actualizacion actualizar software dotfiles git github"
            },
            {
                id: "appearance", title: "Apariencia", tint: "#1c1c1e",
                icon: Theme.systemIcons.darkMode,
                keywords: "oscuro claro modo acento color fondo pantalla wallpaper tamaño grande pequeño escala texto"
            },
            {
                id: "displays", title: "Pantallas", tint: "#0a84ff",
                icon: Theme.systemIcons.sun,
                keywords: "brillo luz nocturna monitor monitores resolucion escala tamaño frecuencia hz "
                          + "rotacion girar vrr duplicar espejo organizar acomodar temperatura calida"
            }
        ],
        [
            {
                id: "keyboard", title: "Teclado", tint: "#8e8e93",
                icon: Theme.systemIcons.device.keyboard,
                keywords: "teclado teclados magic apple mac dell rog asus logitech fn funcion f1 f12 "
                          + "comando command opcion option cmd alt modificadoras distribucion idioma latam "
                          + "español ingles internacional altgr iso bateria brillo launchpad multimedia hid_apple"
            }
        ],
        [
            {
                id: "menubar", title: "Barra de menús", tint: "#5e5ce6",
                icon: Theme.systemIcons.panelTop,
                keywords: "barra ocultar reloj fecha hora escritorio app activa"
            },
            {
                id: "island", title: "Isla dinámica", tint: "#1c1c1e",
                icon: Theme.systemIcons.island,
                keywords: "isla notch musica volumen brillo reproductor airpods teclado iphone telefono"
            },
            {
                id: "spotlight", title: "Spotlight", tint: "#8e8e93",
                icon: Theme.systemIcons.search,
                keywords: "buscar launcher apps historial atajo archivos plocate portapapeles cliphist pegar web buscador google duckduckgo"
            }
        ]
    ]

    readonly property var inside: [
        {
            id: "about", title: "Acerca de", tint: "#8e8e93", parent: "general",
            icon: Theme.systemIcons.laptop,
            keywords: "sistema equipo procesador memoria kernel version hyprland quickshell"
        },
        {
            id: "update", title: "Actualización de software", tint: "#8e8e93", parent: "general",
            icon: Theme.systemIcons.softwareUpdate,
            keywords: "actualizar actualizaciones update dotfiles git github pull rama main reiniciar shell paquetes"
        }
    ]

    readonly property var all: root.withBattery.reduce((list, group) => list.concat(group), [root.airpods])
                                   .concat(root.inside)

    function find(id) {
        return root.all.find(section => section.id === id) ?? null;
    }

    // La que se marca en la barra lateral: la misma, o su padre.
    function sidebarId(id) {
        return root.find(id)?.parent ?? id;
    }

    // Minúsculas y sin acentos: "pantalla" encuentra "Pantallas" y "menus"
    // encuentra "Barra de menús".
    function fold(text) {
        return String(text || "").toLowerCase()
            .replace(/[áàä]/g, "a")
            .replace(/[éèë]/g, "e")
            .replace(/[íìï]/g, "i")
            .replace(/[óòö]/g, "o")
            .replace(/[úùü]/g, "u")
            .replace(/ñ/g, "n");
    }

    // Cada palabra que escribes tiene que aparecer en el título o en las
    // palabras clave, en cualquier orden.
    function search(query) {
        const words = root.fold(query).split(/\s+/).filter(word => word.length > 0);
        if (words.length === 0)
            return [];

        return root.all.filter(section => {
            const haystack = root.fold(section.title + " " + section.keywords);
            return words.every(word => haystack.indexOf(word) >= 0);
        });
    }
}
