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
//   - Se busca solo al arrancar (con un minuto de calma) y cada 6 horas, si
//     "Buscar actualizaciones automáticamente" está encendido. Abrir la
//     página busca otra vez si lo último tiene más de un minuto.
//   - Un avance que lleva más de 5 minutos sin terminar es de un script que
//     se cortó: ya no cuenta como "instalando".
//   - Los paquetes nuevos (piden sudo) no se instalan desde aquí: se dicen
//     cuáles faltan y el comando para instalarlos.

pragma Singleton

import QtQuick
import Quickshell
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

    readonly property var conflicts: root.status.conflict ?? []

    // "repo grim" → { source: "repo", name: "grim" }
    readonly property var missing: (root.status.missing ?? []).map(line => {
        const [source, name] = line.split(" ");
        return { source: source, name: name ?? source };
    })

    readonly property string installCommand: root.repo !== "" ? "cd " + root.repo + " && ./install.sh" : "./install.sh"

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

    readonly property bool busy: ["fetching", "installing", "restarting"].indexOf(root.phase) >= 0
                                 && root.now - root.phaseAt < 300

    readonly property string busyText: ({
        fetching: "Buscando en GitHub…",
        installing: "Instalando " + root.plural(parseInt(root.progress.count ?? "0") || root.behind,
                                                "cambio", "cambios") + "…",
        restarting: "Reiniciando la shell…"
    })[root.phase] ?? ""

    // El último intento falló y sigue habiendo algo que instalar.
    readonly property string failureText: root.phase === "failed" && root.available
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
        if (root.canInstall)
            UpdateRepository.apply(SettingsControl.shown);
    }

    // La hoja de "Más información…": qué commits llegan y qué pasará.
    property bool detailsShown: false

    function openDetails(): void {
        root.detailsShown = root.available;
    }

    function closeDetails(): void {
        root.detailsShown = false;
    }

    function copyInstallCommand(): void {
        UpdateRepository.copy(root.installCommand);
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
    // Un minuto después de arrancar (que la sesión termine de subir y haya
    // red) y luego cada 6 horas. El reloj de `now` mantiene los "hace X".
    Timer {
        interval: 60 * 1000
        running: root.autoCheck
        onTriggered: root.check()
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
        onTriggered: root.now = Date.now() / 1000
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
