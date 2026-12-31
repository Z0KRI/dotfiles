// CASO DE USO: Actualización de software, para tus dotfiles (lo de macOS en
// General › Actualización de software, pero lo que se actualiza es tu repo).
// Reglas:
//   - Hay actualización si tu rama de GitHub tiene commits que tu copia no.
//   - Se puede instalar solo si avanzar es limpio: sin commits tuyos que
//     GitHub no tenga (diverged) y sin cambios sin guardar en archivos que
//     el update también cambia (conflicts). Si no, se dice por qué y cómo.
//   - Instalar siempre reinicia la shell (pkill qs; qs -d), por eso se avisa
//     antes. Si lo pides desde Ajustes, Ajustes se vuelve a abrir aquí al
//     terminar, para que veas cómo salió.
//   - Al encender el equipo se busca, y si hay algo llega una notificación;
//     tocarla abre esta página. Se avisa una vez por encendido de cada
//     versión, y no si ya la programaste para esta noche o estás en la página.
//   - Sin internet (el Wi-Fi puede tardar más que la shell) se reintenta cada
//     minuto, hasta diez veces.
//   - Se busca solo al arrancar (con 20 s de calma) y cada 6 horas, si
//     "Buscar actualizaciones automáticamente" está encendido. Abrir la
//     página busca otra vez si lo último tiene más de un minuto.
//   - Un avance que lleva más de 5 minutos sin terminar es de un script que
//     se cortó: ya no cuenta como "instalando". Los paquetes tienen media
//     hora: pacman puede pasar un buen rato descargando sin decir nada.
//   - Antes de instalar se pide tu contraseña, como en macOS. Con ella se
//     instalan los paquetes de los repos que el update necesite. Los del AUR
//     no: se dicen cuáles faltan y el comando para instalarlos.
//   - También se dice si falta el plugin del vidrio en vivo (hyprglass): nunca
//     se instaló, o Hyprland se actualizó y hay que recompilarlo. Va por la
//     terminal: hyprpm pide ahí la contraseña. Con Liquid Glass apagado, no.
//   - Cancelar la contraseña no es un error: todo queda como estaba.
//   - "Actualizar esta noche" lo deja para la madrugada (de 2:00 a 5:00), si
//     el equipo está encendido; si no, para la noche siguiente. No pide la
//     contraseña: git no la necesita y a esa hora no hay quien la escriba. Los
//     paquetes nuevos quedan como pendientes. Si la pantalla está bloqueada,
//     la shell nueva vuelve bloqueada (LockScreen).
//   - Se intenta una sola vez: si falla, la página dice por qué.
//   - Las novedades salen de los commits que llegan, agrupados por su tipo
//     (Feat, Fix…). Las fusiones no cuentan: no dicen nada nuevo.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.hyprland
import qs.data.system
import qs.domain.settings

Singleton {
    id: root

    readonly property var status: UpdateRepository.status
    readonly property var progress: UpdateRepository.state

    readonly property bool checking: UpdateRepository.checking
    readonly property bool loaded: root.status.checked !== undefined

    // ── Dónde y qué ─────────────────────────────────────────
    readonly property string repo: root.status.repo ?? ""
    readonly property string branch: root.status.branch ?? ""
    readonly property string upstream: root.status.upstream ?? ""

    // "https://github.com/Z0KRI/dotfiles.git" o "git@github.com:Z0KRI/dotfiles"
    // → "github.com/Z0KRI/dotfiles"
    readonly property string source: String(root.status.remote_url ?? "")
        .replace(/^[a-z+]+:\/\//, "")
        .replace(/^[^@\/]+@/, "")
        .replace(/:(?!\d)/, "/")
        .replace(/\.git$/, "")

    readonly property string current: root.status.current ?? ""
    readonly property string currentSubject: root.status.current_subject ?? ""
    readonly property real currentDate: parseInt(root.status.current_date ?? "0")
    readonly property string latest: root.status.latest ?? ""
    readonly property real checkedAt: parseInt(root.status.checked ?? "0")

    readonly property int behind: parseInt(root.status.behind ?? "0") || 0
    readonly property int ahead: parseInt(root.status.ahead ?? "0") || 0

    // Lo que llega, del más nuevo al más viejo.
    readonly property var commits: (root.status.commit ?? []).map(line => {
        const [hash, date, author, ...subject] = line.split("\t");
        return { hash: hash, date: parseInt(date) || 0, author: author ?? "", subject: subject.join("\t") };
    })

    // Lo que llega, contado como en macOS: [{ title, text }]. De cada grupo se
    // dicen los tres más recientes; todos están en "Obtén detalles".
    readonly property var news: {
        const groups = [
            { title: "Novedades", match: /^feat\b/i, items: [] },
            { title: "Correcciones", match: /^(fix|revert)\b/i, items: [] },
            { title: "Diseño", match: /^(style|icon|ui|copy)\b/i, items: [] },
            { title: "Otros cambios", match: /^/, items: [] }
        ];
        for (const commit of root.commits) {
            // "✨ Feat: la tira…" → "Feat: la tira…" (sin el emoji). Las letras
            // van a mano: el motor de QML no entiende \p{L}.
            const subject = commit.subject.replace(/^[^A-Za-zÀ-ÿ0-9]+/, "");
            if (/^merge\b/i.test(subject))
                continue;
            const text = subject.replace(/^[a-z]+(\([^)]*\))?: */i, "");
            groups.find(group => group.match.test(subject)).items
                .push(text.charAt(0).toUpperCase() + text.slice(1).replace(/\.$/, ""));
        }
        return groups.filter(group => group.items.length > 0).map(group => ({
            title: group.title,
            text: group.items.slice(0, 3).join(". ") + "."
                  + (group.items.length > 3 ? " Y " + (group.items.length - 3) + " más." : "")
        }));
    }

    readonly property var conflicts: root.status.conflict ?? []

    // "repo grim" → { source: "repo", name: "grim" }
    readonly property var missing: (root.status.missing ?? []).map(line => {
        const [source, name] = line.split(" ");
        return { source: source, name: name ?? source };
    }).filter(p => p.name !== "hyprglass" || root.wantsHyprglass)

    // Lo de hyprglass se sabe al momento: al cargarlo, o al apagar Liquid
    // Glass, su aviso se quita sin esperar a la siguiente búsqueda.
    readonly property bool wantsHyprglass: HyprglassRepository.wanted && !HyprglassRepository.loaded

    // Encendiste Liquid Glass, o el plugin se descargó: ¿falta?
    onWantsHyprglassChanged: {
        if (root.wantsHyprglass && root.loaded)
            root.check();
    }

    // Los de los repos los instala Ajustes. Los del AUR no: son recetas que
    // escribe cualquiera y corren en tu equipo, así que se revisan en la
    // terminal antes de instalarlos.
    readonly property var missingRepo: root.missing.filter(p => p.source === "repo").map(p => p.name)
    readonly property var missingAur: root.missing.filter(p => p.source === "aur").map(p => p.name)
    readonly property var missingPlugins: root.missing.filter(p => p.source === "plugin").map(p => p.name)

    // Por qué falló el último "Instalar" (vacío si no falló).
    readonly property string packagesFailure: root.phase === "failed" && root.progress.reason === "packages"
                                              ? (root.progress.text ?? "") : ""

    readonly property string installCommand: root.repo !== "" ? "cd " + root.repo + " && ./install.sh" : "./install.sh"

    readonly property string pluginCommand: root.installCommand + " --hyprglass"

    // ── Qué pasa ────────────────────────────────────────────
    //
    // error: no se puede buscar (no es repo, no hay rama...). Con texto.
    readonly property string error: root.status.error ?? ""
    readonly property string errorText: {
        if (root.error === "no-script")
            return "Tu copia de los dotfiles es de antes de update.sh. Actualízala una vez a mano: "
                   + "git -C " + root.repo + " pull";
        return root.status.error_text ?? "";
    }

    // La búsqueda no llegó a GitHub; lo de arriba es lo último que se supo.
    readonly property bool offline: root.status.fetch === "failed"
    readonly property string offlineText: root.status.fetch_error ?? ""

    readonly property bool available: root.error === "" && root.behind > 0

    readonly property bool diverged: root.ahead > 0
    readonly property bool canInstall: root.available && !root.diverged
                                       && root.conflicts.length === 0 && !root.busy

    readonly property string blockedText: {
        if (root.diverged)
            return "Tu copia tiene " + root.plural(root.ahead, "commit", "commits")
                   + " que no está" + (root.ahead === 1 ? "" : "n") + " en GitHub. "
                   + "Súbelo" + (root.ahead === 1 ? "" : "s") + " con git push, o descártalo"
                   + (root.ahead === 1 ? "" : "s") + ", antes de actualizar.";
        if (root.conflicts.length > 0)
            return "Tienes cambios sin guardar en " + root.conflicts.join(", ")
                   + ", y el update también cambia " + (root.conflicts.length === 1 ? "ese archivo" : "esos archivos")
                   + ". Guárdalos con git stash o súbelos antes.";
        return "";
    }

    // Lo que hará instalar, para avisarte antes.
    readonly property var effects: {
        const areas = root.status.area ?? [];
        const out = ["La shell se reinicia: se cierra y vuelve en unos segundos."];
        if (areas.indexOf("hyprland") >= 0)
            out.push("Hyprland recarga su configuración.");
        if (areas.indexOf("install") >= 0)
            out.push("Se revisan los enlaces y las fuentes de install.sh.");
        if (areas.indexOf("blueferry") >= 0)
            out.push("Cambia BlueFerry: para usarlo, corre ./install.sh --blueferry.");
        return out;
    }

    // ── El avance de update.sh ──────────────────────────────
    readonly property string phase: root.progress.state ?? ""
    readonly property real phaseAt: parseInt(root.progress.at ?? "0") || 0

    property real now: Date.now() / 1000

    readonly property bool busy: ["authorizing", "packages", "fetching", "installing", "restarting"].indexOf(root.phase) >= 0
                                 && root.now - root.phaseAt < (root.phase === "packages" ? 1800 : 300)

    // De 0 a 1, para la barra. Lo dice update.sh, paso por paso.
    readonly property real busyProgress: Math.min(1, (parseInt(root.progress.progress ?? "0") || 0) / 100)

    // Todavía no empieza: falta tu contraseña.
    readonly property bool authorizing: root.busy && root.phase === "authorizing"

    readonly property string busyText: ({
        authorizing: "Esperando tu contraseña…",
        packages: "Instalando paquetes…",
        fetching: "Descargando actualización…",
        installing: "Instalando " + root.plural(parseInt(root.progress.count ?? "0") || root.behind,
                                                "cambio", "cambios") + "…",
        restarting: "Reiniciando la shell…"
    })[root.phase] ?? ""

    // El último intento falló y sigue habiendo algo que instalar.
    readonly property string failureText: root.phase === "failed" && root.available && root.packagesFailure === ""
                                          ? (root.progress.text ?? "") : ""

    // La última instalación que terminó bien (null si no hay).
    readonly property var lastInstall: root.phase === "done" ? {
        from: root.progress.from ?? "",
        to: root.progress.to ?? "",
        count: parseInt(root.progress.count ?? "0") || 0,
        at: root.phaseAt
    } : null

    // ── Acciones ────────────────────────────────────────────
    function check(): void {
        UpdateRepository.check();
    }

    // Al abrir la página: si lo último tiene más de un minuto, otra vez.
    function refresh(): void {
        root.now = Date.now() / 1000;
        if (!root.checking && root.now - root.checkedAt > 60)
            root.check();
    }

    function install(): void {
        root.detailsShown = false;
        if (!root.canInstall)
            return;
        root.cancelTonight();
        UpdateRepository.apply(SettingsControl.shown, true);
    }

    function installPackages(): void {
        if (!root.busy && root.missingRepo.length > 0)
            UpdateRepository.installPackages(SettingsControl.shown);
    }

    // ── Esta noche ──────────────────────────────────────────
    readonly property int nightFrom: 2
    readonly property int nightTo: 5

    readonly property bool tonight: PreferencesRepository.updateTonightAt > 0

    // Las próximas 2:00 después de `date`, en hora unix.
    function nextNight(date: date): real {
        const at = new Date(date.getTime());
        at.setHours(root.nightFrom, 0, 0, 0);
        if (at <= date)
            at.setDate(at.getDate() + 1);
        return Math.floor(at.getTime() / 1000);
    }

    // ¿Ya toca? Pasó la hora programada Y es de madrugada: si el equipo estaba
    // apagado, no se instala al encenderlo a media mañana.
    function isNight(date: date, from: real): bool {
        return from > 0 && date.getTime() / 1000 >= from
               && date.getHours() >= root.nightFrom && date.getHours() < root.nightTo;
    }

    function installTonight(): void {
        if (root.canInstall)
            PreferencesRepository.updateTonightAt = root.nextNight(new Date());
    }

    function cancelTonight(): void {
        PreferencesRepository.updateTonightAt = 0;
    }

    function installIfNight(): void {
        if (root.busy || !root.isNight(new Date(), PreferencesRepository.updateTonightAt))
            return;
        // Recién arrancada, la shell aún no sabe dónde está el repo.
        if (!root.loaded) {
            root.check();
            return;
        }
        root.cancelTonight();
        if (root.available)
            UpdateRepository.apply(false, false);
    }

    // La hoja de "Más información…": qué commits llegan y qué pasará.
    property bool detailsShown: false

    function openDetails(): void {
        root.detailsShown = root.available;
    }

    function closeDetails(): void {
        root.detailsShown = false;
    }

    // La hoja de la ⓘ de "Actualizaciones automáticas".
    property bool automaticShown: false

    function openAutomatic(): void {
        root.automaticShown = true;
    }

    function closeAutomatic(): void {
        root.automaticShown = false;
    }

    // Tu repo en el navegador, y la ayuda: la parte "Actualizar" del README,
    // en la misma rama de la que te actualizas.
    function openSource(): void {
        if (root.source !== "")
            OpenerRepository.openUri("https://" + root.source);
    }

    function openHelp(): void {
        root.openReadme("actualizar");
    }

    // Una sección del README (el "?" de cada página que lo tenga).
    function openReadme(section: string): void {
        if (root.source !== "")
            OpenerRepository.openUri("https://" + root.source + "/blob/"
                                     + root.upstream.replace(/^[^\/]+\//, "") + "/README.MD#" + section);
    }

    function copyInstallCommand(): void {
        UpdateRepository.copy(root.installCommand);
    }

    function copyPluginCommand(): void {
        UpdateRepository.copy(root.pluginCommand);
    }

    readonly property bool autoCheck: PreferencesRepository.updateAutoCheck

    function setAutoCheck(on: bool): void {
        PreferencesRepository.updateAutoCheck = on;
    }

    // ── Textos ──────────────────────────────────────────────
    function plural(count: int, one: string, many: string): string {
        return count + " " + (count === 1 ? one : many);
    }

    // Hora unix → "hace un momento", "hace 5 min", "hace 3 h", "ayer",
    // "hace 4 días" o la fecha.
    function ago(seconds: real): string {
        if (!(seconds > 0))
            return "";

        const diff = Math.max(0, root.now - seconds);
        if (diff < 60)
            return "hace un momento";
        if (diff < 3600)
            return "hace " + Math.floor(diff / 60) + " min";
        if (diff < 86400)
            return "hace " + Math.floor(diff / 3600) + " h";
        if (diff < 172800)
            return "ayer";
        if (diff < 7 * 86400)
            return "hace " + Math.floor(diff / 86400) + " días";
        return Qt.formatDate(new Date(seconds * 1000), "d MMM yyyy");
    }

    // ── Solo ────────────────────────────────────────────────
    //
    // 20 s después de arrancar (que la sesión termine de subir) y luego cada 6
    // horas. El reloj de `now` mantiene los "hace X".
    Timer {
        interval: 20 * 1000
        running: root.autoCheck
        onTriggered: root.check()
    }

    property int retries: 0

    Timer {
        interval: 60 * 1000
        repeat: true
        running: root.autoCheck && root.offline && root.retries < 10
        onTriggered: {
            root.retries++;
            root.check();
        }
    }

    Connections {
        target: UpdateRepository

        function onStatusChanged() {
            if (!root.offline)
                root.retries = 0;
            // Después: `available` y compañía aún se están recalculando.
            Qt.callLater(root.announce);
        }

        function onNotificationOpened() {
            SettingsControl.open("update");
        }
    }

    // Avisa de lo que se encontró. Repetirlo no molesta: el repositorio
    // recuerda de qué versión ya avisó.
    function announce(): void {
        const looking = SettingsControl.shown && SettingsControl.section === "update";
        if (!root.autoCheck || !root.available || root.offline || root.busy || root.tonight || looking)
            return;
        UpdateRepository.notify(root.latest, "Actualización disponible",
                                root.plural(root.behind, "cambio nuevo", "cambios nuevos") + " para tus dotfiles.");
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        repeat: true
        running: root.autoCheck
        onTriggered: root.check()
    }

    Timer {
        interval: 30 * 1000
        repeat: true
        running: true
        onTriggered: {
            root.now = Date.now() / 1000;
            root.installIfNight();
        }
    }

    // Cuando update.sh termina (bien o mal) sin reiniciar la shell — ya
    // estabas al día, o algo lo detuvo —, lo de la página tiene que releerse.
    onPhaseChanged: {
        root.now = Date.now() / 1000;
        if (["done", "current", "failed"].indexOf(root.phase) >= 0)
            root.check();
        root.reopenIfAsked();
    }

    // La shell nueva, tras un update pedido desde Ajustes: reabre Ajustes en
    // Actualización de software, una sola vez y solo si acaba de pasar.
    function reopenIfAsked(): void {
        const p = root.progress;
        if (p.reopen !== "1" || ["done", "current", "failed"].indexOf(root.phase) < 0)
            return;
        if (root.phaseAt <= PreferencesRepository.updateSeenAt || root.now - root.phaseAt > 180)
            return;

        PreferencesRepository.updateSeenAt = root.phaseAt;
        SettingsControl.open("update");
    }
}
