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
        id: "airpods", title: AirPods.name, tint: Theme.window.tiles.graphite,
        icon: Theme.systemIcons.airpodsPro,
        keywords: "airpods beats audifonos cancelacion ruido transparencia adaptativo "
                  + "conversacion bateria estuche librepods"
    })

    readonly property var battery: ({
        id: "battery", title: "Batería", tint: Theme.window.tiles.battery,
        icon: Theme.systemIcons.batteryLevel.full,
        keywords: "bateria salud capacidad ciclos carga optimizada bajo consumo energia reposo suspender suspension dormir tapa "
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

    // El orden de macOS Tahoe: conexiones; lo de todo el sistema (General,
    // Apariencia, Pantallas…); avisos y sonido; y al final los aparatos.
    // Batería entra sola tras Red (withBattery) y AirPods arriba de todo.
    readonly property var fixed: [
        [
            {
                id: "wifi", title: "Wi-Fi", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.wifi.high,
                keywords: "red internet inalambrica conexion contraseña"
            },
            {
                id: "bluetooth", title: "Bluetooth", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.bluetooth.on,
                keywords: "audifonos dispositivos emparejar codigo pin teclado mouse bocina"
            },
            {
                id: "network", title: "Red", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.globe,
                keywords: "ethernet cable lan servicio ip dhcp router mascara subred dns "
                          + "tcp proxy mtu mac direccion conexion alambrica"
            }
        ],
        [
            {
                id: "general", title: "General", tint: Theme.window.tiles.gray,
                icon: Theme.systemIcons.settings,
                keywords: "general acerca equipo actualizacion actualizar software dotfiles git github "
                          + "almacenamiento disco taildrop fecha hora idioma region"
            },
            {
                id: "appearance", title: "Apariencia", tint: Theme.window.tiles.black,
                icon: Theme.systemIcons.darkMode,
                keywords: "oscuro claro modo acento color fondo pantalla wallpaper tamaño grande pequeño escala texto liquid glass vidrio cristal transparencia rendimiento impulso interactuar rapido fluidez potencia energia"
            },
            {
                id: "displays", title: "Pantallas", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.sun,
                keywords: "brillo luz nocturna monitor monitores resolucion escala tamaño frecuencia hz "
                          + "rotacion girar vrr duplicar espejo organizar acomodar temperatura calida"
            },
            {
                id: "menubar", title: "Barra de menús", tint: Theme.window.tiles.indigo,
                icon: Theme.systemIcons.panelTop,
                keywords: "barra ocultar reloj fecha hora escritorio app activa"
            },
            {
                id: "island", title: "Isla dinámica", tint: Theme.window.tiles.black,
                icon: Theme.systemIcons.island,
                keywords: "isla notch musica volumen brillo reproductor airpods teclado iphone telefono"
            },
            {
                id: "spotlight", title: "Spotlight", tint: Theme.window.tiles.gray,
                icon: Theme.systemIcons.search,
                keywords: "buscar launcher apps historial atajo archivos plocate portapapeles cliphist pegar web buscador google duckduckgo"
            }
        ],
        [
            {
                id: "notifications", title: "Notificaciones", tint: Theme.window.tiles.red,
                icon: Theme.systemIcons.bell,
                keywords: "no molestar foco concentracion avisos apps historial repetidas duplicadas"
            },
            {
                id: "sound", title: "Sonido", tint: Theme.window.tiles.pink,
                icon: Theme.systemIcons.volume.high,
                keywords: "volumen audio salida entrada microfono bocinas audifonos"
            }
        ],
        [
            {
                id: "users", title: "Usuarios y grupos", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.users,
                keywords: "usuario usuarios cuenta contraseña clave administrador admin grupo grupos "
                          + "inicio sesion automatico gdm crear eliminar borrar persona"
            },
            {
                id: "accounts", title: "Cuentas de internet", tint: Theme.window.tiles.blue,
                icon: Theme.systemIcons.user,
                keywords: "cuenta cuentas google drive gmail correo tailscale claude chatgpt gemini "
                          + "vincular sesion nube"
            },
            {
                id: "keyboard", title: "Teclado", tint: Theme.window.tiles.gray,
                icon: Theme.systemIcons.device.keyboard,
                keywords: "teclado teclados magic apple mac dell rog asus logitech fn funcion f1 f12 "
                          + "comando command opcion option cmd alt modificadoras distribucion idioma latam "
                          + "español ingles internacional altgr iso bateria brillo launchpad multimedia hid_apple "
                          + "autocorreccion corregir ortografia corrector sugerencias diccionario escribir"
            },
            {
                id: "iphone", title: "iPhone", tint: Theme.window.tiles.green,
                icon: Theme.systemIcons.device.phone,
                keywords: "telefono celular blueferry mensajes llamadas"
            }
        ]
    ]

    // Las que viven dentro de otra (`parent`): las de General, en el orden de
    // sus filas, y el detalle de una cuenta de Cuentas de internet.
    readonly property var inside: [
        {
            id: "gdrive", title: "Google Drive", tint: Theme.window.tiles.green, parent: "accounts",
            icon: Theme.systemIcons.externalDrive,
            keywords: "nube archivos carpeta rclone montar espacio"
        },
        {
            id: "about", title: "Acerca de", tint: Theme.window.tiles.gray, parent: "general",
            icon: Theme.systemIcons.laptop,
            keywords: "sistema equipo procesador memoria kernel version hyprland quickshell"
        },
        {
            id: "update", title: "Actualización de software", tint: Theme.window.tiles.gray, parent: "general",
            icon: Theme.systemIcons.softwareUpdate,
            keywords: "actualizar actualizaciones update dotfiles git github pull rama main reiniciar shell paquetes"
        },
        {
            id: "storage", title: "Almacenamiento", tint: Theme.window.tiles.gray, parent: "general",
            icon: Theme.systemIcons.internalDrive,
            keywords: "disco espacio libre ocupado lleno gb particion ssd documentos fotos papelera "
                      + "vaciar cache pacman paquetes limpiar steam juegos"
        },
        {
            id: "taildrop", title: "Taildrop", tint: Theme.window.tiles.blue, parent: "general",
            icon: Theme.systemIcons.taildrop.icon,
            keywords: "airdrop continuidad tailscale enviar recibir mandar compartir archivos "
                      + "descargas dispositivos tailnet"
        },
        {
            id: "datetime", title: "Fecha y hora", tint: Theme.window.tiles.gray, parent: "general",
            icon: Theme.systemIcons.clock,
            keywords: "fecha hora reloj zona horaria automatica ntp sincronizar 24 horas am pm ubicacion ciudad"
        },
        {
            id: "language", title: "Idioma y región", tint: Theme.window.tiles.blue, parent: "general",
            icon: Theme.systemIcons.globe,
            keywords: "idioma idiomas lenguaje español ingles region pais locale formato fecha numeros "
                      + "moneda semana lunes domingo localectl"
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
