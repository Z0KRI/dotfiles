// CASO DE USO: Ajustes › General › Almacenamiento, como en macOS.
// Reglas:
//   - El disco de arriba es el del sistema: el de "/" y, si tu carpeta
//     personal vive en otra partición, también esa (se suman, porque las
//     categorías caen en las dos).
//   - Las categorías, en bytes y en GB de 1000 (como macOS y como lo dice la
//     caja del disco):
//       Arch Linux         lo que instaló pacman (su %SIZE%)
//       Aplicaciones       Flatpak, Snap y AppImage
//       Documentos         Documentos, Escritorio y Descargas
//       Fotos, Música, Videos, Juegos, Desarrollador, Caché, Papelera
//       Caché de paquetes  /var/cache/pacman/pkg
//       Otros archivos     lo de tu carpeta que no cayó en ninguna
//       Datos del sistema  lo que queda: lo ocupado menos todo lo anterior
//                          (registros, /var, otros usuarios…). Solo se sabe
//                          al terminar el desglose.
//   - El desglose se calcula al abrir la página, y no más de una vez cada 5
//     minutos (recorrer tu carpeta cuesta). Los discos se leen siempre.
//   - Recomendaciones: vaciar la papelera (si tiene algo) y limpiar la caché
//     de pacman (si hay más de 100 MB de versiones viejas). Las dos piden
//     confirmación; la de pacman, además, tu contraseña.
//   - Los discos que no son el del sistema salen aparte; la partición EFI
//     (/boot, /efi) no, como macOS no enseña la suya.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.system

Singleton {
    id: root

    readonly property var volumes: StorageRepository.volumes
    readonly property bool loaded: StorageRepository.volumesLoaded

    readonly property var mainVolume: root.volumes.find(volume => volume.target === "/") ?? root.volumes[0] ?? null
    readonly property var homeVolume: root.volumes.find(volume => volume.source === StorageRepository.homeSource) ?? null
    readonly property bool homeSeparate: root.homeVolume !== null && root.mainVolume !== null
                                         && root.homeVolume.source !== root.mainVolume.source

    readonly property var systemVolumes: root.homeSeparate ? [root.mainVolume, root.homeVolume]
                                                           : (root.mainVolume ? [root.mainVolume] : [])

    readonly property real capacity: root.systemVolumes.reduce((total, volume) => total + volume.size, 0)
    readonly property real used: root.systemVolumes.reduce((total, volume) => total + volume.used, 0)
    readonly property real free: root.systemVolumes.reduce((total, volume) => total + volume.free, 0)

    // "Arch Linux" o la etiqueta de la partición, como "Macintosh HD".
    readonly property string name: root.mainVolume?.label || "Arch Linux"

    // "Samsung SSD 980 1TB · NVMe"
    readonly property string diskDescription: {
        if (!root.mainVolume)
            return "";
        const kind = ({ nvme: "NVMe", sata: "SATA", usb: "USB", ata: "ATA", mmc: "eMMC", virtio: "Virtual" })[root.mainVolume.transport] ?? "";
        const parts = [root.mainVolume.model, kind].filter(part => part !== "");
        if (root.homeSeparate)
            parts.push("con /home en otra partición");
        return parts.join(" · ");
    }

    readonly property var otherVolumes: root.volumes.filter(volume =>
        root.systemVolumes.indexOf(volume) < 0
        && !(volume.fstype === "vfat" && /^\/(boot|efi)(\/|$)/.test(volume.target)))

    // ── El desglose ──────────────────────────────────────────
    readonly property var sizes: StorageRepository.sizes
    readonly property bool scanning: StorageRepository.scanning
    readonly property bool scanned: StorageRepository.scannedAt > 0 && !root.scanning
    readonly property int packageCount: StorageRepository.packages

    function size(key): real {
        return Number(root.sizes[key] ?? 0);
    }

    function known(key): bool {
        return root.sizes[key] !== undefined;
    }

    // Lo de tu carpeta que sí cae en alguna categoría.
    readonly property var homeKeys: ["documents", "photos", "music", "videos", "games",
                                     "developer", "apps_home", "cache", "trash"]

    // [{ id, bytes, folder }], solo las que ya se saben.
    readonly property var categories: {
        const list = [];
        const add = (id, bytes, folder) => list.push({ id: id, bytes: Math.max(0, bytes), folder: folder ?? "" });
        const folders = StorageRepository.folders;

        if (root.known("arch"))
            add("arch", root.size("arch"), "/usr");
        if (root.known("apps_system") && root.known("apps_home"))
            add("apps", root.size("apps_home") + root.size("apps_system"), folders.apps_home ?? folders.apps_system);
        for (const key of ["documents", "photos", "music", "videos", "games", "developer", "cache", "trash", "packages"]) {
            if (root.known(key))
                add(key, root.size(key), key === "trash" ? "trash:///" : folders[key]);
        }
        if (root.known("home")) {
            const inHome = root.homeKeys.reduce((total, key) => total + root.size(key), 0);
            add("other", root.size("home") - inHome, folders.home);
        }
        if (root.scanned) {
            const counted = list.reduce((total, category) => total + category.bytes, 0);
            add("system", root.used - counted, "");
        }
        return list;
    }

    // Lo que ocupan las categorías que ya se saben (el resto de lo ocupado
    // es "Calculando…" mientras tanto).
    readonly property real counted: root.categories.reduce((total, category) => total + category.bytes, 0)

    // ── Recomendaciones ──────────────────────────────────────
    readonly property real trashBytes: root.size("trash")
    readonly property real oldPackagesBytes: root.size("packages_old")
    readonly property bool recommendTrash: root.trashBytes > 0
    readonly property bool recommendPackages: root.oldPackagesBytes > 100e6

    readonly property string cleaning: StorageRepository.cleaning
    readonly property string lastError: StorageRepository.lastError

    // La hoja de confirmación: "" | "trash" | "packages"
    property string confirming: ""

    // ── Acciones ─────────────────────────────────────────────
    function refresh(): void {
        StorageRepository.refreshVolumes();
        const age = Date.now() / 1000 - StorageRepository.scannedAt;
        if (!root.scanning && age > 300)
            StorageRepository.scan();
    }

    function ask(what): void {
        root.confirming = what;
    }

    function cancel(): void {
        root.confirming = "";
    }

    function confirm(): void {
        const what = root.confirming;
        root.confirming = "";
        if (what === "trash")
            StorageRepository.emptyTrash();
        else if (what === "packages")
            StorageRepository.cleanPackageCache();
    }

    function open(category): void {
        if (category.folder === "trash:///")
            OpenerRepository.openUri("trash:///");
        else if (category.folder !== "")
            OpenerRepository.openFolder(category.folder);
    }

    // 245110000000 → "245.11 GB", como macOS (de 1000 en 1000).
    function format(bytes): string {
        const value = Math.max(0, Number(bytes) || 0);
        if (value >= 1e12)
            return (value / 1e12).toFixed(2) + " TB";
        if (value >= 1e9)
            return (value / 1e9).toFixed(2) + " GB";
        if (value >= 1e6)
            return (value / 1e6).toFixed(1) + " MB";
        if (value >= 1e3)
            return Math.round(value / 1e3) + " KB";
        return value > 0 ? "1 KB" : "0 KB";
    }

    // Tras limpiar, el disco cambió: se vuelve a medir todo.
    Connections {
        target: StorageRepository

        function onCleaned(what) {
            StorageRepository.refreshVolumes();
            StorageRepository.scan();
        }
    }
}
