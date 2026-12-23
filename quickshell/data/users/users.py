#!/usr/bin/env python3
"""Las cuentas de este equipo, para Ajustes › Usuarios y grupos.

Lo corre data/users/UsersRepository.qml:

    users.py list         las cuentas, los grupos y el inicio automático
    users.py <acción>     un cambio; sus datos llegan en JSON por la entrada

Las contraseñas viajan SIEMPRE por la entrada estándar: los argumentos de un
programa los puede leer cualquiera con `ps`. Tampoco se imprimen ni se guardan.

Quién hace el trabajo
---------------------
  - AccountsService (el servicio que usan GDM y GNOME): crear, borrar, hacer
    administrador, restablecer la contraseña de otro e inicio automático. Es él
    quien pregunta a polkit, y polkit a la ventana de la shell: este script no
    corre como root.
  - pkexec: los grupos, que AccountsService no maneja, y guardar la carpeta de
    quien se borra.
  - passwd: TU contraseña. AccountsService también podría, pero no pediría la
    actual ni sabría del llavero (ver change_own).

Contesta una línea de JSON: {"ok": true} o {"error": "palabra"}. Los textos los
pone domain/users/Users.
"""

import ctypes
import ctypes.util
import grp
import json
import os
import pty
import pwd
import re
import select
import signal
import subprocess
import sys
import time

from gi.repository import Gio, GLib

ACCOUNTS = "org.freedesktop.Accounts"
ACCOUNTS_PATH = "/org/freedesktop/Accounts"
USER = ACCOUNTS + ".User"

# Las cuentas de personas (UID_MIN y UID_MAX de /etc/login.defs en Arch). Por
# debajo son del sistema: ni se enseñan ni se tocan.
FIRST, LAST = 1000, 60000

NAME = re.compile(r"[a-z][a-z0-9_-]{0,31}")

ADMIN = 1  # AccountType: 0 estándar, 1 administrador (el grupo wheel)

# Lo que se tarda en escribir una contraseña no tiene límite.
FOREVER = GLib.MAXINT


class Problem(Exception):
    """Algo que se le dice al usuario: la palabra es la clave del texto."""


# ── D-Bus ───────────────────────────────────────────────────────────

def system():
    try:
        return Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    except GLib.Error as error:
        raise Problem("service") from error


def call(path, interface, method, args=None):
    try:
        return system().call_sync(
            ACCOUNTS, path, interface, method, args, None,
            Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION, FOREVER, None).unpack()
    except GLib.Error as error:
        name = Gio.DBusError.get_remote_error(error) or ""
        if "PermissionDenied" in name or "NotAuthorized" in name or "AccessDenied" in name:
            raise Problem("cancelled") from error
        if "UserExists" in name:
            raise Problem("exists") from error
        if "ServiceUnknown" in name or "NameHasNoOwner" in name:
            raise Problem("service") from error
        raise Problem("failed") from error


def properties(path, interface):
    return call(path, "org.freedesktop.DBus.Properties", "GetAll",
                GLib.Variant("(s)", (interface,)))[0]


def object_of(name):
    return call(ACCOUNTS_PATH, ACCOUNTS, "FindUserByName", GLib.Variant("(s)", (name,)))[0]


def logged_in():
    """Los UID con sesión abierta. Sin logind no se sabe: ninguno."""
    try:
        rows = system().call_sync(
            "org.freedesktop.login1", "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager", "ListUsers", None, None,
            Gio.DBusCallFlags.NONE, 5000, None).unpack()[0]
        return {row[0] for row in rows}
    except GLib.Error:
        return set()


# ── leer ────────────────────────────────────────────────────────────

def people():
    return [entry for entry in pwd.getpwall() if FIRST <= entry.pw_uid < LAST]


def user_groups():
    """Los grupos creados a mano. El que cada cuenta trae con su mismo nombre
    no cuenta: es parte de la cuenta."""
    own = {(entry.pw_gid, entry.pw_name) for entry in people()}
    return [group for group in grp.getgrall()
            if FIRST <= group.gr_gid < LAST and (group.gr_gid, group.gr_name) not in own]


def can_autologin():
    """AccountsService escribe la configuración de GDM y de LightDM. Con otro
    gestor el interruptor no haría nada, así que no se ofrece."""
    unit = os.path.basename(os.path.realpath("/etc/systemd/system/display-manager.service"))
    return unit in ("gdm.service", "lightdm.service")


def read_users():
    active = logged_in()
    users = []
    for entry in people():
        info = properties(object_of(entry.pw_name), USER)
        icon = info.get("IconFile", "")
        users.append({
            "name": entry.pw_name,
            "fullName": info.get("RealName", ""),
            "admin": info.get("AccountType") == ADMIN,
            "me": entry.pw_uid == os.getuid(),
            "active": entry.pw_uid in active,
            "autologin": bool(info.get("AutomaticLogin")),
            "picture": icon if icon and os.access(icon, os.R_OK) else "",
        })
    users.sort(key=lambda user: (not user["me"], user["name"]))
    return users


def do_list(_):
    return {
        "users": read_users(),
        "groups": [{"name": group.gr_name, "members": sorted(group.gr_mem)}
                   for group in sorted(user_groups(), key=lambda group: group.gr_name)],
        "canAutologin": can_autologin(),
    }


# ── comprobar ───────────────────────────────────────────────────────
#
# Ajustes ya no deja pulsar lo que no se puede. Aquí se comprueba otra vez,
# porque entre que se pintó la página y el clic las cosas pueden cambiar.

def new_name(data):
    name = str(data.get("name", ""))
    if not NAME.fullmatch(name):
        raise Problem("name")
    for lookup in (pwd.getpwnam, grp.getgrnam):
        try:
            lookup(name)
        except KeyError:
            continue
        raise Problem("exists")
    return name


def person(data):
    for user in read_users():
        if user["name"] == data.get("name"):
            return user
    raise Problem("gone")


def group_of(data):
    for group in user_groups():
        if group.gr_name == data.get("name"):
            return group
    raise Problem("gone")


def keep_an_admin(user):
    """Sin ningún administrador nadie podría volver a cambiar nada."""
    if user["admin"] and sum(other["admin"] for other in read_users()) < 2:
        raise Problem("lastadmin")


def password_of(data):
    password = str(data.get("password", ""))
    if len(password) < 6 or "\n" in password or "\0" in password:
        raise Problem("weak")
    return password


def hashed(password):
    """yescrypt, lo mismo que usa passwd en Arch. AccountsService recibe esto y
    nunca la contraseña."""
    crypt = ctypes.CDLL(ctypes.util.find_library("crypt") or "libcrypt.so.2")
    crypt.crypt_gensalt.restype = ctypes.c_char_p
    crypt.crypt_gensalt.argtypes = [ctypes.c_char_p, ctypes.c_ulong, ctypes.c_char_p, ctypes.c_int]
    crypt.crypt.restype = ctypes.c_char_p
    crypt.crypt.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
    salt = crypt.crypt_gensalt(b"$y$", 0, None, 0)
    result = crypt.crypt(password.encode(), salt) if salt else None
    if not result or not result.startswith(b"$y$"):
        raise Problem("failed")
    return result.decode()


# ── cuentas ─────────────────────────────────────────────────────────

def do_create(data):
    name = new_name(data)
    full = str(data.get("fullName", "")).strip()
    if re.search(r"[:,\n]", full):  # separan campos en /etc/passwd
        raise Problem("fullname")
    secret = hashed(password_of(data))
    path = call(ACCOUNTS_PATH, ACCOUNTS, "CreateUser",
                GLib.Variant("(ssi)", (name, full, ADMIN if data.get("admin") else 0)))[0]
    try:
        call(path, USER, "SetPassword", GLib.Variant("(ss)", (secret, "")))
    except Problem as problem:
        # La cuenta ya existe, pero sin contraseña no deja entrar a nadie.
        raise Problem("nopassword") from problem
    return {}


def do_admin(data):
    user = person(data)
    if not data.get("admin"):
        if user["me"]:
            raise Problem("self")
        keep_an_admin(user)
    call(object_of(user["name"]), USER, "SetAccountType",
         GLib.Variant("(i)", (ADMIN if data.get("admin") else 0,)))
    return {}


# Guarda la carpeta y solo entonces borra la cuenta. `set -e`: si tar falla, no
# se borra nada. Va todo en un pkexec para pedir la contraseña una sola vez;
# AccountsService no le vuelve a preguntar a root.
ARCHIVE = """set -eu
dir="/home/Usuarios eliminados"
mkdir -p -m 700 -- "$dir"
file="$dir/$1 $(date +%Y-%m-%d_%H%M%S).tar.gz"
trap 'rm -f -- "$file.part"' EXIT
( umask 077; tar -C "$(dirname -- "$3")" -czpf "$file.part" -- "$(basename -- "$3")" )
mv -- "$file.part" "$file"
busctl --system --timeout=1800 call org.freedesktop.Accounts /org/freedesktop/Accounts \\
    org.freedesktop.Accounts DeleteUser xb "$2" true
"""


def do_delete(data):
    user = person(data)
    if user["me"]:
        raise Problem("self")
    if user["active"]:
        raise Problem("active")
    keep_an_admin(user)
    entry = pwd.getpwnam(user["name"])
    home = data.get("home")

    if home == "archive":
        # Solo una carpeta normal de /home: nunca "/", un enlace o la de otro.
        folder = entry.pw_dir
        if os.path.dirname(folder) != "/home" or os.path.islink(folder) or not os.path.isdir(folder):
            raise Problem("home")
        as_root("/bin/sh", "-c", ARCHIVE, "sh", entry.pw_name, str(entry.pw_uid), folder)
    elif home in ("keep", "delete"):
        call(ACCOUNTS_PATH, ACCOUNTS, "DeleteUser",
             GLib.Variant("(xb)", (entry.pw_uid, home == "delete")))
    else:
        raise Problem("failed")
    return {}


def do_autologin(data):
    """`name` vacío: apagarlo."""
    if data.get("name"):
        call(object_of(person(data)["name"]), USER, "SetAutomaticLogin", GLib.Variant("(b)", (True,)))
        return {}
    for user in read_users():
        if user["autologin"]:
            call(object_of(user["name"]), USER, "SetAutomaticLogin", GLib.Variant("(b)", (False,)))
    return {}


# ── contraseñas ─────────────────────────────────────────────────────

def do_password(data):
    user = person(data)
    password = password_of(data)
    if user["me"]:
        return change_own(str(data.get("current", "")), password)
    call(object_of(user["name"]), USER, "SetPassword",
         GLib.Variant("(ss)", (hashed(password), "")))
    return {}


def change_own(current, password):
    """La tuya, con passwd, que comprueba la actual.

    El llavero (donde las apps guardan sus claves) se abre con la contraseña de
    tu sesión. En Arch passwd no se lo cuenta, y se quedaría con la vieja: al
    volver a entrar estaría cerrado. Por eso se cambia aquí también.
    """
    run_passwd(current, password)
    return {} if change_keyring(current, password) else {"warning": "keyring"}


def run_passwd(current, password):
    # passwd solo conversa con una terminal: se le da una de mentira (pty). En
    # inglés, para reconocer lo que pregunta.
    pid, terminal = pty.fork()
    if pid == 0:
        os.environ["LC_ALL"] = "C"
        try:
            os.execvp("passwd", ["passwd"])
        finally:
            os._exit(127)

    seen, asked_new, asked_current = "", 0, 0
    deadline = time.monotonic() + 30
    reason = "failed"
    try:
        while time.monotonic() < deadline:
            if not select.select([terminal], [], [], 1)[0]:
                continue
            try:
                chunk = os.read(terminal, 1024)
            except OSError:  # passwd terminó
                break
            if not chunk:
                break
            seen += chunk.decode(errors="replace")

            if re.search(r"retype new password: *$", seen, re.I):
                answer = password
            elif re.search(r"new password: *$", seen, re.I):
                asked_new += 1
                reason = "weak"
                if asked_new > 1:  # no le gustó y vuelve a preguntar
                    break
                answer = password
            elif re.search(r"current password: *$", seen, re.I):
                asked_current += 1
                reason = "wrong"
                if asked_current > 1:
                    break
                answer = current
            else:
                continue
            seen = ""
            os.write(terminal, (answer + "\n").encode())
    finally:
        os.close(terminal)
        done, status = os.waitpid(pid, os.WNOHANG)
        if not done:
            # Cerrada la terminal, passwd sale solo; si no, se le corta.
            for _ in range(20):
                time.sleep(0.1)
                done, status = os.waitpid(pid, os.WNOHANG)
                if done:
                    break
            else:
                os.kill(pid, signal.SIGKILL)
                _, status = os.waitpid(pid, 0)
    if os.waitstatus_to_exitcode(status) != 0:
        raise Problem(reason)


def change_keyring(current, password):
    """¿Quedó el llavero con la nueva? Si no hay llavero, no hay nada que
    cambiar y también vale."""
    login = "/org/freedesktop/secrets/collection/login"
    path = os.path.join(GLib.get_user_data_dir(), "keyrings", "login.keyring")
    if not os.path.exists(path):
        return True

    def ask(bus, interface, method, args):
        return bus.call_sync(
            "org.gnome.keyring", "/org/freedesktop/secrets", interface, method, args,
            None, Gio.DBusCallFlags.NONE, 10000, None).unpack()

    try:
        # La misma conexión de principio a fin: el llavero olvida la sesión en
        # cuanto se cierra.
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        session = ask(bus, "org.freedesktop.Secret.Service", "OpenSession",
                      GLib.Variant("(sv)", ("plain", GLib.Variant("s", ""))))[1]
        secret = lambda text: (session, b"", text.encode(), "text/plain")
        ask(bus, "org.gnome.keyring.InternalUnsupportedGuiltRiddenInterface",
            "ChangeWithMasterPassword",
            GLib.Variant("(o(oayays)(oayays))", (login, secret(current), secret(password))))
        return True
    except GLib.Error:
        return False


# ── grupos ──────────────────────────────────────────────────────────

def as_root(*command):
    code = subprocess.run(["pkexec", *command], stdin=subprocess.DEVNULL,
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
    # 126: cerraste la ventana. 127: no se pudo autorizar.
    if code in (126, 127):
        raise Problem("cancelled")
    if code != 0:
        raise Problem("failed")


def do_group_create(data):
    as_root("/usr/bin/groupadd", new_name(data))
    return {}


def do_group_delete(data):
    group = group_of(data)
    if any(entry.pw_gid == group.gr_gid for entry in pwd.getpwall()):
        raise Problem("primary")
    as_root("/usr/bin/groupdel", group.gr_name)
    return {}


def do_group_members(data):
    group = group_of(data)
    known = {entry.pw_name for entry in people()}
    wanted = set(data.get("members", []))
    if not wanted <= known:
        raise Problem("gone")
    # Los que no salen en Ajustes (cuentas del sistema) se quedan como estaban.
    members = sorted(wanted | (set(group.gr_mem) - known))
    as_root("/usr/bin/gpasswd", "-M", ",".join(members), group.gr_name)
    return {}


ACTIONS = {
    "list": do_list,
    "create": do_create,
    "admin": do_admin,
    "delete": do_delete,
    "autologin": do_autologin,
    "password": do_password,
    "group-create": do_group_create,
    "group-delete": do_group_delete,
    "group-members": do_group_members,
}


def main():
    action = ACTIONS.get(sys.argv[1] if len(sys.argv) == 2 else "")
    if action is None:
        sys.exit("uso: users.py " + "|".join(ACTIONS))
    try:
        data = {} if action is do_list else json.loads(sys.stdin.readline())
        answer = {"ok": True, **action(data)}
    except Problem as problem:
        answer = {"error": str(problem)}
    except Exception:  # sin el detalle: podría llevar algo que escribiste
        answer = {"error": "failed"}
    print(json.dumps(answer))


if __name__ == "__main__":
    main()
