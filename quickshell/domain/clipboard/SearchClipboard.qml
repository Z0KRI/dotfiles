pragma Singleton

// pragma Singleton va en la PRIMERA línea a propósito: el escáner de
// Quickshell solo lo busca en la cabecera, y la cabecera termina en la
// primera línea que tenga una llave, aunque sea un comentario.
//
// CASO DE USO: el historial del portapapeles, como el de macOS Tahoe.
// Reglas:
//   - Sin texto: todo el historial, lo más nuevo arriba.
//   - Con texto: cada palabra tiene que estar en lo que se lee de la fila
//     (el texto, el tipo, el dominio del enlace, el nombre del archivo).
//   - Elegir PEGA en la ventana donde estabas (se puede cambiar en Ajustes
//     para que solo copie). Ctrl + Enter y el botón de copiar solo copian.
//   - Las terminales pegan con Ctrl + Shift + V; en ellas Ctrl + V no pega,
//     manda un ^V literal. Se reconocen por su clase de Hyprland.
//   - Cada entrada dice QUÉ es, CUÁNDO se copió y DE QUÉ APP vino:
//     "Texto · Copiado 10:07" y la insignia de la app sobre su ícono. El qué
//     se adivina por la forma del texto; el cuándo y el de dónde los apunta
//     el vigilante (data/clipboard/store.sh). Lo copiado antes de tener el
//     vigilante no trae ni hora ni app: sale sin ellas.
//   - "Olvidar después de" (Ajustes) borra lo que ya pasó de ese tiempo. Lo
//     que no tiene hora no se borra nunca: no hay forma de saber su edad.
//   - Con el historial en pausa, lo que copias no se guarda (lo que ya
//     estaba se queda).
//
// No importa domain/time (el reloj) a propósito: el reloj importa a
// Spotlight, y Spotlight importa a este. Un círculo de módulos. El formato
// de 12 o 24 horas se lee directo de las preferencias.

import QtQuick
import Quickshell
import qs.data.applications
import qs.data.clipboard
import qs.data.hyprland
import qs.data.system
import qs.domain.taildrop

Singleton {
    id: root

    readonly property bool available: ClipboardRepository.available
    readonly property bool loaded: ClipboardRepository.loaded
    readonly property bool empty: ClipboardRepository.entries.length === 0

    // ── ajustes ───────────────────────────────────────────────────

    readonly property bool pastes: PreferencesRepository.launcherPaste

    function setPastes(on): void {
        PreferencesRepository.launcherPaste = on;
    }

    // "Historial del portapapeles": encendido = guardando.
    readonly property bool recording: !ClipboardRepository.paused

    function setRecording(on): void {
        ClipboardRepository.setPaused(!on);
    }

    // Horas que se guarda cada cosa; 0 = para siempre.
    readonly property int forgetAfter: PreferencesRepository.clipboardForgetHours

    readonly property var forgetOptions: [
        { value: 8, label: "8 horas" },
        { value: 24, label: "1 día" },
        { value: 168, label: "1 semana" },
        { value: 0, label: "Nunca" }
    ]

    function setForgetAfter(hours): void {
        PreferencesRepository.clipboardForgetHours = hours;
        root.forget();
    }

    // Lo que coincide sale también en Spotlight (Super + Espacio).
    readonly property bool inSpotlight: PreferencesRepository.launcherClipboard

    function setInSpotlight(on): void {
        PreferencesRepository.launcherClipboard = on;
    }

    // ── leer ──────────────────────────────────────────────────────

    // Las clases de terminal (hyprctl activewindow -j | grep class).
    // Va dentro de una función y no en una propiedad: una propiedad `var`
    // convierte la expresión regular a un tipo de Qt y pierde test().
    function isTerminal(appId) {
        return /^(com\.mitchellh\.ghostty|dev\.warp\.Warp|kitty|Alacritty|foot|org\.wezfurlong\.wezterm)$/.test(appId);
    }

    function refresh(): void {
        ClipboardRepository.refresh();
    }

    // Copiaste algo con el panel abierto: se vuelve a leer, y lo nuevo
    // aparece arriba sin cerrar y abrir. Con el panel cerrado no hace falta:
    // se lee al abrirlo.
    Connections {
        target: ClipboardRepository

        function onStored() {
            if (ClipboardControl.shown)
                ClipboardRepository.refresh();
        }

        // Cada lectura nueva pasa por la regla de "Olvidar después de".
        function onEntriesChanged() {
            root.forget();
        }
    }

    // Lo que coincide, ya descrito (ver describe()).
    function find(query, limit) {
        const words = String(query ?? "").trim().toLowerCase().split(/\s+/).filter(word => word.length > 0);
        const out = [];

        for (const entry of ClipboardRepository.entries) {
            const item = root.describe(entry);
            const text = item.search;
            if (words.every(word => text.indexOf(word) >= 0))
                out.push(item);
            if (out.length >= limit)
                break;
        }
        return out;
    }

    // ── qué es cada entrada ───────────────────────────────────────
    //
    // {
    //   kind:    "image" | "file" | "link" | "command" | "code" | "text"
    //   key:     el id de cliphist (único)
    //   title:   lo que se lee: el texto en una línea, "Imagen PNG", el
    //            nombre del archivo…
    //   type:    el tipo en palabras ("Texto", "Enlace", "Documento PDF")
    //   detail:  lo que va después del tipo ("github.com", "800 × 600"), o ""
    //   copied:  "Copiado 10:07", "Copiado ayer"… ("" si no se sabe)
    //   subtitle: los tres juntos, con " · "
    //   mono:    true si se lee mejor en monoespaciada (código, comandos)
    //   icon:    ícono del tema para el cuadro grande ("text-x-generic")
    //   image:   miniatura, si es imagen ("" mientras no exista)
    //   badge:   ícono del tema de la app de la que vino ("" si no se sabe)
    //   app:     la clase de esa app ("zen"), para no perderla al volver a
    //            copiar
    //   path:    la ruta, si es un archivo
    //   url:     la dirección, si es un enlace
    //   search:  todo lo de arriba en minúsculas, para filtrar
    //   target:  la entrada de cliphist, para pegarla o borrarla
    // }
    //
    // Las expresiones van aquí adentro y no en propiedades: una propiedad
    // `var` convierte la expresión regular a un tipo de Qt y pierde exec().
    function describe(entry) {
        const preview = String(entry.preview || "");
        const meta = ClipboardRepository.meta[entry.id] ?? null;
        const app = meta ? meta.app : "";

        const item = {
            kind: "text", key: entry.id, title: "", type: "", detail: "",
            copied: meta ? root.copiedLabel(meta.time) : "",
            mono: false, icon: "", image: "",
            badge: root.iconForApp(app), app: app,
            path: "", url: "", extension: "",
            target: entry
        };

        // cliphist describe las imágenes así: "[[ binary data 23 KiB png 800x600 ]]".
        const binary = /^\[\[ binary data (.+) ([a-z0-9]+) (\d+)x(\d+) \]\]$/i.exec(preview);
        const text = preview.replace(/\s+/g, " ").trim();
        const files = binary ? [] : root.filesIn(text);

        if (binary) {
            Object.assign(item, {
                kind: "image",
                title: "Imagen " + binary[2].toUpperCase(),
                type: binary[3] + " × " + binary[4],
                detail: binary[1],
                icon: "image-x-generic",
                image: ClipboardRepository.thumbs[entry.id] ?? "",
                extension: binary[2].toLowerCase()
            });
        } else if (files.length > 0) {
            // Copiado desde Nautilus (o una ruta que escribiste).
            const first = files[0];
            const name = first.slice(first.lastIndexOf("/") + 1) || first;
            const kind = root.fileType(name);
            Object.assign(item, {
                kind: "file",
                title: files.length > 1 ? files.length + " elementos" : name,
                type: files.length > 1 ? "Archivos" : kind.label,
                icon: files.length > 1 ? "folder" : kind.icon,
                image: files.length === 1 && kind.image ? "file://" + first : "",
                path: files.length === 1 ? first : "",
                extension: root.extensionOf(name)
            });
        } else {
            const kind = root.kindOf(text);
            Object.assign(item, {
                kind: kind,
                title: text || " ",
                type: root.labels[kind],
                mono: kind === "command" || kind === "code",
                icon: root.icons[kind]
            });

            if (kind === "link") {
                const host = /^[a-z]+:\/\/(?:www\.)?([^\/?#:]+)/i.exec(text);
                item.url = text;
                item.detail = host ? host[1] : "";
                // El cuadro grande de un enlace es tu navegador, como en macOS
                // es Safari.
                item.icon = root.browserIcon || "text-html";
            }
        }

        // Copiado en el mismo navegador: la insignia repetiría el ícono.
        if (item.badge === item.icon)
            item.badge = "";

        item.subtitle = [item.type, item.detail, item.copied].filter(part => part !== "").join(" · ");
        item.search = [item.title, item.type, item.detail, AppRepository.nameFor(app)].join(" ").toLowerCase();
        return item;
    }

    readonly property var labels: ({
        link: "Enlace",
        command: "Comando",
        code: "Código",
        text: "Texto"
    })

    // Nombres estándar de freedesktop: casi todos los temas los traen. Si el
    // tuyo no, la fila pone un glifo (ResultIcon).
    readonly property var icons: ({
        link: "text-html",
        command: "utilities-terminal",
        code: "text-x-script",
        text: "text-x-generic"
    })

    // Adivinar es adivinar: el orden importa. Lo más fácil de reconocer va
    // primero (un enlace no tiene espacios y empieza con su esquema).
    function kindOf(text) {
        if (/^(https?|ftp):\/\/\S+$/i.test(text))
            return "link";

        // Una palabra de comando seguida de una opción (-x, --algo), una
        // tubería, o sudo al principio: "qs -p ~/x", "ls | grep", "sudo …".
        if (/^(sudo\s+)?[a-z][\w.+-]*\s+(.*\s)?(--?[\w-]+|\|)(\s|$)/.test(text) || /^sudo\s/.test(text))
            return "command";

        // Llaves, punto y coma, flechas, asignaciones o llamadas: código.
        if (/[{};]|=>|\w\(.*\)|^\s*(const|let|var|function|import|def|class|return)\b/.test(text))
            return "code";

        return "text";
    }

    // ── archivos ──────────────────────────────────────────────────
    //
    // Nautilus copia los archivos como direcciones file:// (o rutas, según
    // la versión), una por línea; cliphist las junta con espacios. Si TODO
    // lo copiado son rutas, es una copia de archivos.
    function filesIn(text) {
        if (text === "")
            return [];

        const home = Quickshell.env("HOME");
        const parts = text.split(" ");
        const paths = [];

        for (const part of parts) {
            if (/^file:\/\/\/\S*$/.test(part)) {
                try {
                    paths.push(decodeURIComponent(part.slice("file://".length)));
                } catch (error) {
                    return [];
                }
            } else if (/^~\/\S+$/.test(part)) {
                paths.push(home + part.slice(1));
            } else if (/^\/\S+$/.test(part) && part.length > 1) {
                paths.push(part);
            } else {
                return [];
            }
        }
        // Una ruta suelta con espacios (/home/yo/Mis cosas) llega partida:
        // se da por buena solo si cada pedazo parece ruta, y si no, es texto.
        return paths;
    }

    function extensionOf(name) {
        const dot = name.lastIndexOf(".");
        return dot > 0 ? name.slice(dot + 1).toLowerCase() : "";
    }

    // Por extensión: lo que dice Finder en "Clase" y el ícono de freedesktop.
    readonly property var fileTypes: ({
        png: ["Imagen PNG", "image-x-generic", true],
        jpg: ["Imagen JPEG", "image-x-generic", true],
        jpeg: ["Imagen JPEG", "image-x-generic", true],
        gif: ["Imagen GIF", "image-x-generic", true],
        webp: ["Imagen WebP", "image-x-generic", true],
        svg: ["Imagen SVG", "image-x-generic", true],
        avif: ["Imagen AVIF", "image-x-generic", true],
        heic: ["Imagen HEIC", "image-x-generic", false],
        pdf: ["Documento PDF", "application-pdf", false],
        doc: ["Documento de Word", "x-office-document", false],
        docx: ["Documento de Word", "x-office-document", false],
        odt: ["Documento de texto", "x-office-document", false],
        rtf: ["Documento RTF", "x-office-document", false],
        xls: ["Hoja de cálculo", "x-office-spreadsheet", false],
        xlsx: ["Hoja de cálculo", "x-office-spreadsheet", false],
        ods: ["Hoja de cálculo", "x-office-spreadsheet", false],
        csv: ["Valores separados por comas", "x-office-spreadsheet", false],
        ppt: ["Presentación", "x-office-presentation", false],
        pptx: ["Presentación", "x-office-presentation", false],
        odp: ["Presentación", "x-office-presentation", false],
        txt: ["Texto sin formato", "text-x-generic", false],
        md: ["Markdown", "text-x-generic", false],
        mp3: ["Audio MP3", "audio-x-generic", false],
        flac: ["Audio FLAC", "audio-x-generic", false],
        wav: ["Audio WAV", "audio-x-generic", false],
        ogg: ["Audio Ogg", "audio-x-generic", false],
        m4a: ["Audio AAC", "audio-x-generic", false],
        mp4: ["Película MPEG-4", "video-x-generic", false],
        mkv: ["Video Matroska", "video-x-generic", false],
        webm: ["Video WebM", "video-x-generic", false],
        mov: ["Película QuickTime", "video-x-generic", false],
        zip: ["Archivo ZIP", "package-x-generic", false],
        tar: ["Archivo tar", "package-x-generic", false],
        gz: ["Archivo comprimido", "package-x-generic", false],
        xz: ["Archivo comprimido", "package-x-generic", false],
        zst: ["Archivo comprimido", "package-x-generic", false],
        "7z": ["Archivo 7-Zip", "package-x-generic", false],
        rar: ["Archivo RAR", "package-x-generic", false],
        sh: ["Script de shell", "text-x-script", false],
        py: ["Script de Python", "text-x-script", false],
        js: ["JavaScript", "text-x-script", false],
        ts: ["TypeScript", "text-x-script", false],
        qml: ["Documento QML", "text-x-script", false],
        lua: ["Script de Lua", "text-x-script", false],
        php: ["Script de PHP", "text-x-script", false],
        html: ["Documento HTML", "text-html", false],
        css: ["Hoja de estilos CSS", "text-css", false],
        json: ["Documento JSON", "text-x-generic", false],
        iso: ["Imagen de disco", "media-optical", false],
        desktop: ["Lanzador de aplicación", "application-x-desktop", false]
    })

    // { label, icon, image }. Sin extensión no se sabe si es carpeta o
    // archivo (~/Proyectos/dotfiles, /etc/hosts): se dice "Ruta" y lleva la
    // carpeta, que es lo más común.
    function fileType(name) {
        const extension = root.extensionOf(name);
        if (extension === "")
            return { label: "Ruta", icon: "folder", image: false };

        const known = root.fileTypes[extension];
        if (known)
            return { label: known[0], icon: known[1], image: known[2] };

        return { label: "Documento " + extension.toUpperCase(), icon: "text-x-generic", image: false };
    }

    // ── apps ──────────────────────────────────────────────────────

    // La clase de Hyprland ("zen", "com.mitchellh.ghostty") → su ícono.
    function iconForApp(appId) {
        if (!appId)
            return "";
        return AppRepository.entryFor(appId)?.icon ?? "";
    }

    readonly property string browserIcon: root.iconForApp(ClipboardRepository.browserId)

    // ── hora ──────────────────────────────────────────────────────

    readonly property var months: ["ene", "feb", "mar", "abr", "may", "jun",
                                   "jul", "ago", "sep", "oct", "nov", "dic"]

    // Como macOS: la hora si fue hoy, "ayer", y si no, el día.
    function copiedLabel(seconds) {
        if (!seconds)
            return "";

        const date = new Date(seconds * 1000);
        const now = new Date();
        const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
        const day = 24 * 60 * 60 * 1000;

        if (date.getTime() >= startOfToday)
            return "Copiado " + root.clockText(date);
        if (date.getTime() >= startOfToday - day)
            return "Copiado ayer";

        const label = date.getDate() + " " + root.months[date.getMonth()];
        return "Copiado el " + (date.getFullYear() === now.getFullYear() ? label : label + " " + date.getFullYear());
    }

    // "10:07" o "10:07 a.m.", según Ajustes › Fecha y hora.
    function clockText(date) {
        const minutes = String(date.getMinutes()).padStart(2, "0");
        if (PreferencesRepository.clock24h)
            return String(date.getHours()).padStart(2, "0") + ":" + minutes;

        const hours = date.getHours() % 12 || 12;
        return hours + ":" + minutes + (date.getHours() < 12 ? " a.m." : " p.m.");
    }

    // ── olvidar ───────────────────────────────────────────────────

    // Lo que ya pasó del tiempo de "Olvidar después de". Solo lo que tiene
    // hora: lo de antes del vigilante no se toca.
    function forget(): void {
        if (root.forgetAfter <= 0)
            return;

        const limit = Date.now() / 1000 - root.forgetAfter * 3600;
        const old = ClipboardRepository.entries
            .filter(entry => {
                const meta = ClipboardRepository.meta[entry.id];
                return meta && meta.time > 0 && meta.time < limit;
            })
            .map(entry => entry.line);

        if (old.length > 0)
            ClipboardRepository.removeMany(old);
    }

    // Aunque no abras el panel, una vez por hora se revisa qué caducó.
    Timer {
        interval: 60 * 60 * 1000
        repeat: true
        triggeredOnStart: true
        running: root.forgetAfter > 0
        onTriggered: ClipboardRepository.refresh()
    }

    // ── acciones ──────────────────────────────────────────────────
    //
    // Lo que sale en el menú del clic derecho, según qué es la entrada.
    // { id, text, icon, closes }: `icon` es el nombre del glifo en
    // Theme.systemIcons.clipboard (el glifo en sí es de la vista); `closes`
    // dice si el panel se cierra al elegirla. "-" es una raya.
    function actionsFor(item) {
        if (!item)
            return [];

        const list = [
            { id: "paste", text: "Pegar", icon: "paste", closes: true },
            { id: "copy", text: "Copiar", icon: "copy", closes: false }
        ];

        if (item.kind === "link")
            list.push({ id: "browser", text: "Abrir en el navegador", icon: "browser", closes: true });

        if (item.kind === "image" || (item.kind === "file" && item.path !== ""))
            list.push({ id: "open", text: "Abrir", icon: "open", closes: true });

        if (item.kind === "file" && item.path !== "")
            list.push({ id: "reveal", text: "Mostrar en la carpeta", icon: "reveal", closes: true });

        if ((item.kind === "image" || (item.kind === "file" && item.path !== "")) && Taildrop.installed)
            list.push({ id: "share", text: "Enviar con Taildrop…", icon: "share", closes: true });

        list.push("-", { id: "remove", text: "Eliminar", icon: "remove", closes: false });
        return list;
    }

    function run(item, action): void {
        if (!item)
            return;

        switch (action) {
        case "paste":
            root.choose(item, false);
            break;
        case "copy":
            root.choose(item, true);
            break;
        case "browser":
            OpenerRepository.openUri(item.url);
            break;
        case "open":
            if (item.kind === "image")
                ClipboardRepository.imageFile(item.target, item.extension, path => OpenerRepository.openFile(path));
            else
                OpenerRepository.openFile(item.path);
            break;
        case "reveal":
            OpenerRepository.reveal(item.path);
            break;
        case "share":
            if (item.kind === "image")
                ClipboardRepository.imageFile(item.target, item.extension, path => Taildrop.pick([path]));
            else
                Taildrop.pick([item.path]);
            break;
        case "remove":
            root.remove(item);
            break;
        }
    }

    // ── elegir ────────────────────────────────────────────────────

    // `copyOnly`: Ctrl + Enter o el botón de copiar. Recibe la entrada ya
    // descrita (la de find()).
    function choose(item, copyOnly): void {
        if (!item)
            return;

        if (copyOnly || !root.pastes) {
            ClipboardRepository.copy(item.target.line, item.app);
            return;
        }

        const mods = root.isTerminal(HyprlandRepository.activeAppId) ? "CTRL SHIFT" : "CTRL";
        ClipboardRepository.paste(item.target.line, mods, item.app);
    }

    function remove(item): void {
        if (item)
            ClipboardRepository.remove(item.target.line);
    }

    // Todo el historial. Sin vuelta atrás: quien llama pide confirmación.
    function clear(): void {
        ClipboardRepository.wipe();
    }
}
