pragma Singleton

// CASO DE USO: Usuarios y grupos, como en macOS.
// Reglas:
//   - Ver no pide nada. Cambiar cualquier cosa pide la contraseña de un
//     administrador (la ventana de la shell). La tuya pide la que tienes ahora.
//   - No puedes quitarte a ti lo de administrador ni borrarte, ni dejar el
//     equipo sin ningún administrador: nadie podría volver a cambiar nada.
//   - No se borra a quien tiene la sesión abierta.
//   - Una contraseña tiene 6 caracteres o más: es lo mínimo que Arch acepta
//     cuando alguien cambia la suya.
//   - Borrar una cuenta pregunta por su carpeta. Lo marcado de entrada es
//     guardarla: lo único que no tiene vuelta atrás es eliminarla.
//   - Hay una sola hoja a la vez (`sheet`). Las que salen de los detalles de
//     alguien (contraseña, eliminar) vuelven ahí al cancelar.
//
// De macOS faltan, a propósito, el usuario invitado y los servidores de cuentas
// de red: aquí no hay nada detrás que los haga funcionar.

import QtQuick
import Quickshell
import qs.data.users

Singleton {
    id: root

    readonly property int minPassword: 6

    readonly property bool loaded: UsersRepository.loaded
    readonly property bool busy: UsersRepository.action !== ""
    readonly property string listErrorText: UsersRepository.listError === "" ? "" : root.explain(UsersRepository.listError)

    // [{ …, title, role }]: con el nombre que se enseña y qué es.
    readonly property var users: UsersRepository.users.map(user => Object.assign({}, user, {
        title: user.fullName !== "" ? user.fullName : user.name,
        role: user.admin ? "Administrador" : "Estándar"
    }))
    readonly property var groups: UsersRepository.groups

    function refresh(): void {
        UsersRepository.refresh();
    }

    // ── inicio automático ───────────────────────────────────────
    readonly property bool canAutologin: UsersRepository.canAutologin
    readonly property string autologin: root.users.find(user => user.autologin)?.name ?? ""
    readonly property var autologinOptions: [{ value: "", label: "Desactivado" }]
        .concat(root.users.map(user => ({ value: user.name, label: user.title })))

    function setAutologin(name: string): void {
        root.start("autologin", { name: name },
                   name === "" ? "quitar el inicio de sesión automático"
                               : "iniciar sesión automáticamente como " + root.titleOf(name));
    }

    // ── la hoja abierta ─────────────────────────────────────────
    //
    // "", "user", "add", "password", "delete", "group-add", "group" o
    // "group-delete".
    property string sheet: ""
    property string selectedUser: ""
    property string selectedGroup: ""

    // Debajo de los campos de la hoja, o en la página si no hay hoja.
    property string error: ""
    // Salió bien, pero hay algo que decir.
    property string notice: ""

    readonly property var user: root.users.find(user => user.name === root.selectedUser) ?? null
    readonly property var group: root.groups.find(group => group.name === root.selectedGroup) ?? null

    readonly property int admins: root.users.filter(user => user.admin).length

    // Por qué no se le puede quitar lo de administrador ("" = sí se puede).
    readonly property string adminLock: !root.user?.admin ? ""
        : root.user.me ? "No puedes quitarte a ti los permisos de administrador."
        : root.admins < 2 ? "Es el único administrador de este equipo." : ""

    // Por qué no se puede borrar.
    readonly property string deleteLock: root.user?.active ? "Tiene la sesión abierta: ciérrala para poder eliminarla."
        : root.adminLock

    function titleOf(name: string): string {
        return root.users.find(user => user.name === name)?.title ?? name;
    }

    function open(sheet: string): void {
        root.error = "";
        root.notice = "";
        root.sheet = sheet;
    }

    function openUser(name: string): void {
        root.selectedUser = name;
        root.open("user");
    }

    function openGroup(name: string): void {
        root.selectedGroup = name;
        root.open("group");
    }

    // Cancelar. Con un cambio en marcha no se cierra: la ventana de la
    // contraseña sigue ahí, y es ella la que se cancela.
    function back(): void {
        if (root.busy)
            return;
        root.open(root.sheet === "password" || root.sheet === "delete" ? "user"
                : root.sheet === "group-delete" ? "group" : "");
    }

    // Al cerrar Ajustes.
    function close(): void {
        root.open("");
    }

    // ── comprobar lo que se escribe ─────────────────────────────

    // "Ana López" → "analopez": minúsculas, sin acentos ni espacios, y que
    // empiece por letra (lo que Linux acepta para una cuenta).
    function suggest(fullName: string): string {
        return fullName.toLowerCase()
            .replace(/[áàäâã]/g, "a").replace(/[éèëê]/g, "e").replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o").replace(/[úùüû]/g, "u").replace(/ñ/g, "n").replace(/ç/g, "c")
            .replace(/[^a-z0-9_-]/g, "").replace(/^[^a-z]+/, "").slice(0, 32);
    }

    // Qué le falta al nombre de una cuenta o grupo ("" = está bien).
    function nameProblem(name: string): string {
        if (name === "")
            return "";
        if (!/^[a-z][a-z0-9_-]{0,31}$/.test(name))
            return root.explain("name");
        return root.users.some(user => user.name === name) || root.groups.some(group => group.name === name)
            ? root.explain("exists") : "";
    }

    function passwordProblem(password: string, again: string): string {
        if (password !== "" && password.length < root.minPassword)
            return root.explain("weak");
        // Mientras vas escribiendo la segunda igual que la primera, no se queja.
        return again !== "" && !password.startsWith(again) ? "Las contraseñas no coinciden." : "";
    }

    function passwordReady(password: string, again: string): bool {
        return password.length >= root.minPassword && password === again;
    }

    // ── cambios ─────────────────────────────────────────────────
    function start(action: string, data: var, purpose: string): void {
        if (root.busy)
            return;
        root.error = "";
        root.notice = "";
        UsersRepository.run(action, data, purpose);
    }

    function create(fullName: string, name: string, password: string, admin: bool): void {
        root.start("create", { fullName: fullName.trim(), name: name, password: password, admin: admin },
                   "crear la cuenta de " + (fullName.trim() || name));
    }

    // Aceptar en los detalles: solo si cambió algo.
    function saveUser(admin: bool): void {
        if (!root.user || admin === root.user.admin) {
            root.back();
            return;
        }
        root.start("admin", { name: root.user.name, admin: admin },
                   (admin ? "hacer administrador a " : "quitar los permisos de administrador a ") + root.user.title);
    }

    function changePassword(current: string, password: string): void {
        if (!root.user)
            return;
        // La tuya la comprueba passwd con la actual: ahí polkit no pregunta.
        root.start("password", { name: root.user.name, current: current, password: password },
                   root.user.me ? "" : "restablecer la contraseña de " + root.user.title);
    }

    // home: "archive", "keep" o "delete".
    function deleteUser(home: string): void {
        if (root.user && root.deleteLock === "")
            root.start("delete", { name: root.user.name, home: home }, "eliminar la cuenta de " + root.user.title);
    }

    function createGroup(name: string): void {
        root.start("group-create", { name: name }, "crear el grupo «" + name + "»");
    }

    function saveGroup(members: var): void {
        if (!root.group || members.slice().sort().join() === root.group.members.slice().sort().join()) {
            root.back();
            return;
        }
        root.start("group-members", { name: root.group.name, members: members },
                   "cambiar quién está en el grupo «" + root.group.name + "»");
    }

    function deleteGroup(): void {
        if (root.group)
            root.start("group-delete", { name: root.group.name }, "eliminar el grupo «" + root.group.name + "»");
    }

    Connections {
        target: UsersRepository

        function onFinished(action, ok, reason, warning) {
            if (!ok) {
                // Cancelar la contraseña no es un error.
                root.error = reason === "cancelled" ? "" : root.explain(reason);
                return;
            }
            root.open(action === "password" ? "user" : "");
            if (action === "password")
                root.notice = warning === "keyring" ? root.explain("keyring") : "Contraseña cambiada.";
        }
    }

    function explain(reason: string): string {
        switch (reason) {
        case "service":
            return "No responde el servicio de cuentas (accountsservice). Mira si falta en General › Actualización de software.";
        case "name":
            return "Usa minúsculas, números, guion o guion bajo, y empieza por una letra.";
        case "fullname":
            return "El nombre completo no puede llevar comas ni dos puntos.";
        case "exists":
            return "Ya hay una cuenta o un grupo con ese nombre.";
        case "gone":
            return "Ya no existe: alguien lo cambió desde otro sitio.";
        case "weak":
            return "La contraseña debe tener " + root.minPassword + " caracteres o más.";
        case "wrong":
            return "Tu contraseña actual no es esa.";
        case "nopassword":
            return "La cuenta se creó, pero sin contraseña, así que no puede entrar. Pónsela con Restablecer…";
        case "keyring":
            return "Contraseña cambiada. Tu llavero se quedó con la anterior: al volver a entrar te la pedirá.";
        case "self":
            return "No puedes hacerle eso a tu propia cuenta.";
        case "active":
            return "Esa cuenta tiene la sesión abierta.";
        case "lastadmin":
            return "Es el único administrador de este equipo.";
        case "home":
            return "Su carpeta no está en /home, así que no se puede guardar en un archivo. No se borró nada.";
        case "primary":
            return "Es el grupo principal de alguna cuenta: no se puede eliminar.";
        }
        return "No se pudo hacer el cambio.";
    }
}
