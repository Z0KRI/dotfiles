pragma Singleton

// pragma Singleton va en la primera línea (ver TaildropRepository).
//
// CASO DE USO: tus cuentas de Google Drive, listas para dibujar.
//
// Reglas:
//   - Una cuenta conectada está siempre montada: no hay interruptor. Lo único
//     que se puede hacer con ella es desvincularla.
//   - La primera se llama "gdrive"; a las demás les pones un nombre
//     ("trabajo" → gdrive-trabajo, en ~/GoogleDrive-trabajo).
//   - Las demás reusan el ID y el secreto de la primera.
//   - Con algo por subir no se puede desvincular.
//   - Un problema con Google (sin conexión, permiso caducado) se dice antes
//     que el estado de la carpeta: es lo que explica lo demás.
//   - Sin correo todavía, la cuenta se llama como su remoto.

import QtQuick
import Quickshell
import qs.data.gdrive
import qs.data.system
import qs.domain.settings

Singleton {
    id: root

    readonly property bool loaded: GDriveRepository.loaded
    readonly property bool locked: GDriveRepository.listError === "locked"
    readonly property bool installed: GDriveRepository.listError !== "missing"

    // La que se ve en Ajustes › Cuentas de internet › Google Drive.
    property string selected: ""
    readonly property var current: root.accounts.find(account => account.remote === root.selected)
                                   ?? root.accounts[0] ?? null

    // "23,7 GB". En base 1024, como lo cuenta Google.
    function sizeText(bytes): string {
        const units = ["bytes", "KB", "MB", "GB", "TB"];
        let value = bytes;
        let unit = 0;
        while (value >= 1024 && unit < units.length - 1) {
            value /= 1024;
            unit++;
        }
        const shown = value >= 100 || unit === 0 ? Math.round(value) : Number(value.toFixed(1));
        return String(shown).replace(".", ",") + " " + units[unit];
    }

    // [{ remote, name, path, folder, on, status, level, usageText }]
    // level: "ok", "off", "busy" o "problem" (el color lo pone la página).
    readonly property var accounts: GDriveRepository.accounts.map(account => {
        const info = GDriveRepository.details[account.remote] ?? {};
        const on = account.state === "active" || account.state === "activating";

        let level = "ok";
        let status = "Conectada";
        if (info.error === "signin") {
            level = "problem";
            status = "Google ya no acepta el permiso: vuelve a iniciar sesión";
        } else if (info.error === "offline") {
            level = "problem";
            status = "Sin conexión con Google";
        } else if (account.state === "activating") {
            level = "busy";
            status = "Conectando…";
        } else if (account.state === "failed") {
            level = "problem";
            status = "No se pudo montar la carpeta";
        } else if (!on) {
            level = "off";
            status = "Su carpeta no está montada";
        }

        return {
            remote: account.remote,
            name: info.email || account.remote,
            path: account.path,
            folder: account.path.replace(Quickshell.env("HOME"), "~"),
            on: on,
            status: status,
            level: level,
            // Qué botón la arregla: "signin", "start" o "".
            fix: info.error === "signin" ? "signin" : on ? "" : "start",
            usageText: info.total > 0
                ? root.sizeText(info.used) + " de " + root.sizeText(info.total) : ""
        };
    })

    function watch(): void {
        GDriveRepository.watch();
    }

    function unwatch(): void {
        GDriveRepository.unwatch();
    }

    function open(account): void {
        OpenerRepository.openFolder(account.path);
    }

    function openGuide(): void {
        OpenerRepository.openFile(GDriveRepository.guide);
    }

    // ── agregar ──────────────────────────────────────────────────

    // La hoja de Añadir cuenta está abierta.
    property bool adding: false
    property string addError: ""

    readonly property bool busy: GDriveRepository.action !== ""

    // Se fijan al abrir la hoja: si cambiaran mientras esperas al navegador,
    // los campos aparecerían y desaparecerían.
    property bool needsName: false
    property bool needsClient: true

    function startAdd(): void {
        root.addError = "";
        root.needsName = root.accounts.some(account => account.remote === "gdrive");
        root.needsClient = root.accounts.length === 0;
        root.adding = true;
    }

    // "Mi Trabajo" → "mi-trabajo": el nombre acaba en una carpeta y en un
    // servicio de systemd.
    function slug(name): string {
        return String(name).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            .replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
    }

    function add(name, clientId, clientSecret): void {
        const slug = root.slug(name);
        if (root.needsName && slug === "") {
            root.addError = "Usa letras o números en el nombre.";
            return;
        }
        root.addError = "";
        GDriveRepository.run("add", root.needsName ? "gdrive-" + slug : "gdrive",
                             String(clientId).trim(), String(clientSecret).trim());
    }

    function cancelAdd(): void {
        root.adding = false;
        if (GDriveRepository.action === "add")
            GDriveRepository.cancel();
    }

    // ── arreglar y desvincular ───────────────────────────────────

    // Lo último que falló con una cuenta: { remote, text }.
    property var problem: ({ remote: "", text: "" })

    function repair(account): void {
        root.problem = { remote: "", text: "" };
        GDriveRepository.run(account.fix, account.remote);
    }

    // La cuenta por la que se está preguntando, o null.
    property var removing: null

    function askRemove(account): void {
        root.problem = { remote: "", text: "" };
        root.removing = account;
    }

    function cancelRemove(): void {
        root.removing = null;
    }

    function confirmRemove(): void {
        const account = root.removing;
        root.removing = null;
        if (account)
            GDriveRepository.run("remove", account.remote);
    }

    // Las palabras del script, en cristiano.
    function explain(reason): string {
        switch (reason) {
        case "client":
            return "Ese ID no parece correcto: termina en .apps.googleusercontent.com.";
        case "secret":
            return "Falta el secreto del cliente.";
        case "exists":
            return "Ya tienes una cuenta con ese nombre.";
        case "duplicate":
            return "Esa cuenta ya está conectada. Elige otra en el navegador.";
        case "cancelled":
            return "No se terminó de iniciar sesión en Google. Inténtalo otra vez.";
        case "mount":
            return "La cuenta quedó conectada, pero su carpeta no se pudo montar.";
        case "pending":
            return "Todavía hay archivos por subir. Espera a que terminen y vuelve a intentarlo.";
        case "locked":
            return "Tu llavero está cerrado: ábrelo y vuelve a intentarlo.";
        case "missing":
            return "Falta rclone. Instálalo en General › Actualización de software.";
        }
        return "Algo salió mal. Inténtalo otra vez.";
    }

    Connections {
        target: GDriveRepository

        function onFinished(action, remote, ok, reason) {
            if (action === "add") {
                // La cuenta anterior no tenía ID propio que reusar.
                if (reason === "client" || reason === "secret")
                    root.needsClient = true;
                root.addError = ok ? "" : root.explain(reason);
                if (ok)
                    root.adding = false;
            } else if (!ok) {
                root.problem = { remote: remote, text: root.explain(reason) };
            } else if (action === "remove") {
                root.selected = "";
                if (SettingsControl.section === "gdrive")
                    SettingsControl.go("accounts");
            }
        }
    }
}
