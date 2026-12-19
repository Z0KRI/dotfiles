pragma Singleton

// TEMA: el logo de cada app que notifica: su símbolo (un glifo de la Nerd
// Font) y sus colores.
//
// Cada app de la tabla lleva:
//
//   glyph   el símbolo.
//   tint    el color del fondo del logo, el de la marca. Es el cuadrito de
//           Ajustes y el círculo de la tarjeta de notificación.
//   ink     el color del símbolo encima del tint. Si no se pone, blanco. Hace
//           falta cuando la marca es un símbolo de color sobre fondo claro u
//           oscuro: Amazon es la sonrisa naranja sobre azul casi negro, el
//           Calendario es rojo sobre blanco.
//
// Los colores salen de Simple Icons (el registro abierto de colores de marca,
// tomados de la guía de cada empresa) cuando la marca está ahí; Plata, de su
// propia guía de marca. BBVA, ChatGPT, Cinépolis, Amazon, Mercado Libre,
// Santander, Liverpool y las apps de Apple no están: esos son los de su
// ícono. Stimuler y Totalplay son aproximados.
//
// Las apps con `icon` tienen además su icono real (un PNG con forma de iOS en
// assets/app-icons, bajado de dashboard-icons): las vistas lo prefieren sobre
// el glifo. Las demás usan el glifo de color de aquí. Una app que no está en
// la tabla se queda como antes: la campana, en gris (computadora) o verde
// (iPhone).

import QtQuick
import Quickshell

Singleton {
    id: root

    // La familia de los logos de marca: Apple no los tiene en SF Symbols, así
    // que vienen de la Nerd Font. Lo genérico (la campana, el teléfono, la
    // batería) es SF, como el resto de los íconos de la shell.
    readonly property string defaultFamily: Theme.font.mono

    // Cuando no reconocemos nada: una campana, la misma del Centro de control.
    readonly property string fallback: Theme.systemIcons.bell
    readonly property string fallbackFamily: Theme.font.icon

    // Por TIPO de notificación, y gana sobre la tabla de abajo: una llamada es
    // un teléfono aunque la haya lanzado WhatsApp. SF salvo el globo de
    // Mensajes, que no está en la fuente de SF (sigue en la Nerd Font).
    readonly property var byKind: ({
        "call": { glyph: Theme.systemIcons.call.phone, family: Theme.font.icon },
        "missed-call": { glyph: Theme.systemIcons.call.phone, family: Theme.font.icon },
        "phone-message": { glyph: "\uf075", family: Theme.font.mono },
        "phone-battery": { glyph: Theme.systemIcons.batteryLevel.low, family: Theme.font.icon }
    })

    // El color del símbolo de cada tipo cuando va solo sobre fondo oscuro (la
    // isla): verde las llamadas y Mensajes, rojo la perdida, como el iPhone.
    readonly property var kindMarks: ({
        "call": "#34c759",
        "missed-call": "#ff3b30",
        "phone-message": "#34c759"
    })

    // El orden importa: gana la primera que encaje. Por eso "gmail" va antes
    // que "mail" y "google", y "messenger" antes que "facebook".
    readonly property var byApp: [
        { match: "warp", glyph: Theme.systemIcons.launcher.command, tint: "#01a4ff", family: Theme.font.icon },
        { match: "x", glyph: "\ue8c9", tint: "#000000", exact: true, icon: "x" },
        { match: "tv", glyph: "\udb81\udd02", tint: "#000000", icon: "appletv" },
        { match: "amazon", glyph: "\uf270", tint: "#232f3e", ink: "#ff9900", icon: "amazon" },
        { match: "outlook", glyph: "\ueb1b", tint: "#0078d4", icon: "outlook" },
        { match: "uber", glyph: "\ued31", tint: "#000000", icon: "uber" },
        { match: "coppel", glyph: "\udb80\udf06", tint: "#0266ae", ink: "#ffd100" },
        { match: "youtube", glyph: "\uf16a", tint: "#ff0000", icon: "youtube" },
        { match: "netflix", glyph: "\udb81\udf46", tint: "#000000", ink: "#e50914", icon: "netflix" },
        { match: "spotify", glyph: "\uf1bc", tint: "#1ed760", icon: "spotify" },
        { match: "health", glyph: "\uf004", tint: "#ffffff", ink: "#ff2d55" },
        { match: "salud", glyph: "\uf004", tint: "#ffffff", ink: "#ff2d55" },
        { match: "fitness", glyph: "\udb81\udf0e", tint: "#000000", ink: "#fa114f" },
        { match: "reddit", glyph: "\uf281", tint: "#ff4500", icon: "reddit" },
        { match: "gmail", glyph: "\udb80\udeab", tint: "#ea4335" },
        { match: "google", glyph: "\ue7f0", tint: "#4285f4" },
        { match: "whatsapp", glyph: "\uf232", tint: "#25d366", icon: "whatsapp" },
        { match: "telegram", glyph: "\uf2c6", tint: "#26a5e4" },
        { match: "instagram", glyph: "\uf16d", tint: "#ff0069" },
        { match: "messenger", glyph: "\uf25f", tint: "#0866ff", icon: "messenger" },
        { match: "facebook", glyph: "\uf09a", tint: "#0866ff", icon: "facebook" },
        { match: "twitter", glyph: "\uf099", tint: "#1da1f2" },
        { match: "slack", glyph: "\uf198", tint: "#4a154b" },
        { match: "liverpool", glyph: "\udb81\udc9a", tint: "#e10098" },
        { match: "mercado pago", glyph: "\udb84\ude18", tint: "#00b1ea", icon: "mercadopago" },
        { match: "mercado libre", glyph: "\udb84\ude18", tint: "#ffe600", ink: "#2d3277", icon: "mercadolibre" },
        { match: "nu", glyph: "\udb82\udefb", tint: "#820ad1", exact: true },
        { match: "picsart", glyph: "\udb82\udefd", tint: "#c209c1", icon: "picsart" },
        { match: "pinterest", glyph: "\uf0d2", tint: "#bd081c", icon: "pinterest" },
        { match: "plata", glyph: "\udb83\udfef", tint: "#ff5000", exact: true, icon: "plata" },
        { match: "santander", glyph: "\udb80\ude38", tint: "#ec0000" },
        { match: "stimuler", glyph: "\udb81\uddcb", tint: "#7b3fe4", icon: "stimuler" },
        { match: "threads", glyph: "\udb80\udc65", tint: "#000000", icon: "threads" },
        { match: "ticketmaster", glyph: "\udb81\udd16", tint: "#026cdf", icon: "ticketmaster" },
        { match: "tiktok", glyph: "\udb80\udf87", tint: "#000000", icon: "tiktok" },
        { match: "totalplay", glyph: "\udb81\udc69", tint: "#4b2a85", ink: "#40e0d0", icon: "totalplay" },
        { match: "bbva", glyph: "\udb80\udc70", tint: "#004481", icon: "bbva" },
        { match: "chatgpt", glyph: "\udb81\udea9", tint: "#000000", icon: "chatgpt" },
        { match: "claude", glyph: "\udb81\udec4", tint: "#d97757", icon: "claude" },
        { match: "cinépolis", glyph: "\udb80\udf81", tint: "#002d72", ink: "#ffc72c", icon: "cinepolis" },
        { match: "cinepolis", glyph: "\udb80\udf81", tint: "#002d72", ink: "#ffc72c", icon: "cinepolis" },
        { match: "find my", glyph: "\udb80\udda4", tint: "#34c759" },
        { match: "buscar", glyph: "\udb80\udda4", tint: "#34c759" },
        { match: "fortnite", glyph: "\udb80\ude97", tint: "#000000", icon: "fortnite" },
        { match: "blueman", glyph: "\uf293", tint: "#0082fc" },
        { match: "bluetooth", glyph: "\uf293", tint: "#0082fc" },
        { match: "software", glyph: "\udb81\udeb0", tint: "#0a84ff" },
        { match: "thunderbird", glyph: "\uf0e0", tint: "#0a84ff" },
        { match: "mail", glyph: "\uf0e0", tint: "#0a84ff" },
        { match: "correo", glyph: "\uf0e0", tint: "#0a84ff" },
        { match: "calendar", glyph: "\uf073", tint: "#ffffff", ink: "#ff3b30" },
        { match: "calendario", glyph: "\uf073", tint: "#ffffff", ink: "#ff3b30" },
        { match: "wallet", glyph: "\uf09d", tint: "#000000" },
        { match: "cartera", glyph: "\uf09d", tint: "#000000" },
        { match: "phone", glyph: "\uf095", tint: "#34c759" },
        { match: "teléfono", glyph: "\uf095", tint: "#34c759" },
        { match: "mensaje", glyph: "\uf075", tint: "#34c759" },
        { match: "message", glyph: "\uf075", tint: "#34c759" },
        { match: "signal", glyph: "\uf075", tint: "#3b45fd" },
        { match: "discord", glyph: "\uf1ff", tint: "#5865f2", icon: "discord" },
        { match: "steam", glyph: "\udb81\udcd3", tint: "#000000", icon: "steam" },
        { match: "github", glyph: "\udb80\udea4", tint: "#181717" },
        { match: "twitch", glyph: "\udb81\udd43", tint: "#9146ff" },
        { match: "zen", glyph: "\ue745", tint: "#f76f53", icon: "zen" },
        { match: "firefox", glyph: "\uf269", tint: "#ff7139" },
        { match: "chrom", glyph: "\uf268", tint: "#4285f4" },
        { match: "code", glyph: "\uf121", tint: "#007acc" }
    ]

    // Navegadores. Sus notificaciones son de sitios web, cada una con su
    // propio icono. En las notificaciones NO se usa la marca del navegador
    // (ni su tile ni su color): se muestra el icono que trae la notificación
    // sobre el fondo gris de siempre. En Ajustes sí sale su icono, porque
    // ahí la fila representa a la app.
    readonly property var browsers: ["zen", "firefox", "chrome", "chromium",
        "brave", "edge", "vivaldi", "opera", "librewolf"]

    function isBrowser(appName): bool {
        const name = String(appName || "").toLowerCase();
        return root.browsers.some(b => name.indexOf(b) !== -1);
    }

    // El tipo primero, el nombre después, la campana al final.
    function glyph(appName, kind): string {
        const direct = root.byKind[String(kind || "")];

        if (direct)
            return direct.glyph;

        return root.forApp(appName);
    }


    function family(appName, kind): string {
        const direct = root.byKind[String(kind || "")];

        if (direct)
            return direct.family;

        return root.familyForApp(appName);
    }

    // La primera que encaje con el nombre, o null. Encaja por trozo
    // ("WhatsApp Business" con "whatsapp"), salvo las que llevan
    // `exact: true`: esas solo con una PALABRA entera del nombre. Es para los
    // nombres cortos: "x" por trozo encaja con "Firefox", "Xbox" o "Dropbox".
    function entryFor(appName) {
        const name = String(appName || "").toLowerCase();
        const words = name.split(/[^a-z0-9áéíóúüñ]+/);

        return root.byApp.find(entry => entry.exact
            ? words.includes(entry.match)
            : name.indexOf(entry.match) !== -1) ?? null;
    }

    function forApp(appName): string {
        return root.entryFor(appName)?.glyph ?? root.fallback;
    }

    function familyForApp(appName): string {
        const entry = root.entryFor(appName);

        if (!entry)
            return root.fallbackFamily;

        return entry.family ?? root.defaultFamily;
    }

    // El icono real de la app (un PNG con forma de iOS en assets/app-icons),
    // o "" si no lo tenemos. Las vistas lo prefieren sobre el glifo.
    function iconSource(appName): string {
        const file = root.entryFor(appName)?.icon ?? "";
        return file !== "" ? Quickshell.shellPath("assets/app-icons/" + file + ".png") : "";
    }

    // ── colores ───────────────────────────────────────────────────

    // El fondo del logo, o "" si la app no está en la tabla: cada vista
    // decide entonces su color de siempre.
    function tintForApp(appName): string {
        return root.entryFor(appName)?.tint ?? "";
    }

    // El símbolo encima de `tintForApp`.
    function inkForApp(appName): string {
        return root.entryFor(appName)?.ink ?? "#ffffff";
    }

    // El símbolo SOLO, sin cuadrito, sobre un fondo oscuro (la isla es negra).
    // Va el color que más se reconoce de la marca:
    //   - el ink si es de color y se ve sobre negro (la sonrisa naranja de
    //     Amazon, el rojo del Calendario);
    //   - si no, el tint (el verde de WhatsApp);
    //   - y si el tint es negro o casi (X, ChatGPT, el azul marino de BBVA),
    //     blanco: sobre la isla negra no se vería.
    // "" si la app no está en la tabla.
    function markForApp(appName): string {
        const entry = root.entryFor(appName);

        if (!entry)
            return "";

        // Un ink oscuro (el azul marino de Mercado Libre) tampoco se vería:
        // entonces va el tint, y si tampoco, blanco.
        if (entry.ink && root.contrastOnBlack(entry.ink) >= 3)
            return entry.ink;

        return root.contrastOnBlack(entry.tint) < 3 ? "#ffffff" : entry.tint;
    }

    // Lo mismo, pero con el tipo primero: una llamada es verde aunque la haya
    // lanzado WhatsApp.
    function mark(appName, kind): string {
        const k = String(kind || "");

        if (root.byKind[k])
            return root.kindMarks[k] ?? "";

        return root.markForApp(appName);
    }

    // Cuánto se distingue un color sobre negro: la razón de contraste de las
    // pautas de accesibilidad (WCAG), de 1 (negro) a 21 (blanco). Por debajo
    // de 3 un símbolo ya cuesta verlo.
    //
    // Se mide así y no con un promedio simple de los canales porque el ojo
    // no ve igual cada color: el rosa de Instagram se ve de sobra sobre
    // negro y el azul marino de BBVA no, aunque "pesen" parecido.
    function contrastOnBlack(hex): real {
        const c = Qt.color(hex);
        const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        const luminance = 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
        return (luminance + 0.05) / 0.05;
    }
}
