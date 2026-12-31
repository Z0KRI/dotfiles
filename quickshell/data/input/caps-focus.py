#!/usr/bin/env python3
"""El campo de texto con el foco, por accesibilidad (AT-SPI), por stdout.

Lo arranca data/input/CapsLockRepository.qml y vive lo que vive la shell.
Completa a caps-caret.c donde el método de entrada no basta:

  - Code (Electron/Chromium): por text-input solo manda un cuadro de
    500×500 que no dice dónde está el cursor. Por accesibilidad sí lo dice,
    y avisa en cada tecla. Hace falta `"editor.accessibilitySupport": "on"`
    en Code.

  - Los popovers de GTK4 (Renombrar en Archivos): GTK cuenta el cursor
    desde la esquina del popover y Hyprland lo suma a la de la ventana, así
    que la pastilla de caps-caret sale arriba a la izquierda. Aquí se dice
    dónde está ese popover (GTK lo marca con la capa POPUP), y caps-caret
    mueve la pastilla esa distancia.

Todo va RELATIVO A LA VENTANA de la app: en Wayland una app no sabe en qué
parte de la pantalla está. La shell le suma la posición de la ventana, que
sí sabe Hyprland, y compara el `pid` para no usar el campo de otra app.

Solo trabaja mientras la shell se lo pide (Bloq Mayús encendido): el resto
del tiempo solo recuerda cuál es el último campo con el foco, sin preguntarle
nada a nadie.

Mensajes (stdout, una línea JSON cada uno)
------------------------------------------
    {"focus": {"pid": 123,
               "pids": [124, 130],                        los demás procesos
                                                          de la misma app, si
                                                          va aislada (Flatpak)
               "toolkit": "Gecko",                        de qué está hecha
                                                          la app (GTK, Qt,
                                                          Gecko, Chromium)
               "caret": {"x":..,"y":..,"h":..} | null,   el cursor, si la
                                                          app lo dice
               "popup": {"x":..,"y":..} | null}}          la esquina del
                                                          popover, si está
                                                          en uno
    {"focus": null}          no hay campo de texto con el foco
    {"error": "…"}           sin AT-SPI

Entrada (stdin): "active 1 <pid>" o "active 0". El pid es el de la ventana
activa: al empezar, el campo con el foco se busca en esa app (si no, no se
sabría hasta la próxima tecla). Si stdin se cierra, termina.
"""

import json
import os
import re
import sys
import time

try:
    import gi

    gi.require_version("Atspi", "2.0")
    from gi.repository import Atspi, Gio, GLib
except (ImportError, ValueError) as error:
    print(json.dumps({"error": f"sin AT-SPI: {error}"}), flush=True)
    sys.exit(1)


# Las capas de AT-SPI: GTK4 pone los popovers en POPUP; lo demás, en WIDGET.
POPUP_LAYER = Atspi.ComponentLayer.POPUP

# Los roles que cuentan como campo de texto.
TEXT_ROLES = {"text", "entry", "password text", "terminal", "document text",
              "paragraph", "editbar", "combo box", "spin button"}

# La shell, que es quien arranca este script. Sus propios campos (el
# lanzador, el portapapeles) no se miran: no los cubre esta pastilla, y
# preguntarle cosas a Qt por accesibilidad le hace soltar un aviso en el log.
SHELL_PID = os.getppid()

# ── Apps aisladas (Flatpak) ──
#
# Una app de Flatpak no habla con el bus de accesibilidad directamente sino a
# través de un intermediario (xdg-dbus-proxy), así que el pid que da AT-SPI es
# el del intermediario y no el de la ventana, y la shell no los emparejaría
# nunca. Los dos viven en el mismo grupo de systemd, uno por cada vez que
# abres la app (app-flatpak-<app>-<instancia>.scope): los procesos de ese grupo
# son "la misma app". Solo se mira en esos grupos: en cualquier otro (una app
# abierta desde una terminal comparte el de la terminal) sería emparejar de más.
FLATPAK_SCOPE = re.compile(r"^0::(/.*/app-flatpak-[^/]+\.scope)$", re.M)
PEERS_TTL = 10      # segundos: el proceso de la ventana no cambia; los demás van y vienen

peers = {}          # pid → (cuándo se leyó, [pids del mismo grupo])


def peers_of(pid):
    """Los demás procesos de la misma app aislada, o [] si no lo es."""
    known = peers.get(pid)
    now = time.monotonic()
    if known and now - known[0] < PEERS_TTL:
        return known[1]
    found = []
    try:
        with open(f"/proc/{pid}/cgroup") as f:
            scope = FLATPAK_SCOPE.search(f.read())
        if scope:
            with open(f"/sys/fs/cgroup{scope.group(1)}/cgroup.procs") as f:
                found = sorted(int(line) for line in f if line.strip() and int(line) != pid)
    except (OSError, ValueError):
        found = []
    peers[pid] = (now, found)
    return found


def same_app(pid, other):
    return pid == other or other in peers_of(pid)


focused = None      # el último campo con el foco (el objeto de AT-SPI)
active = False      # la shell quiere saber (Bloq Mayús encendido)
last = None         # lo último que se dijo, para no repetirlo


def say(message):
    global last
    line = json.dumps(message)
    if line != last:
        last = line
        print(line, flush=True)


def extents(acc, offset):
    """La caja de una letra en coordenadas de la ventana, o None."""
    try:
        box = Atspi.Text.get_character_extents(acc, offset, Atspi.CoordType.WINDOW)
    except GLib.Error:
        return None
    return box if box.height > 0 else None


# El "hueco" con que un texto marca que ahí va otro objeto metido.
EMBEDDED = "\ufffc"


def holder(acc):
    """El objeto que de verdad tiene el cursor.

    En los campos armados por piezas (la caja de WhatsApp, Gmail, los
    editores de las páginas) el campo con el foco no tiene letras: tiene un
    hueco por párrafo, y el texto y el cursor están dentro de ese párrafo. Al
    campo de fuera el cursor siempre le sale al principio, y la pastilla se
    quedaba ahí en vez de seguir lo que escribes. Se baja mientras el cursor
    caiga en un hueco."""
    for _ in range(8):
        try:
            offset = Atspi.Text.get_caret_offset(acc)
            if offset < 0 or offset >= Atspi.Text.get_character_count(acc):
                return acc
            if Atspi.Text.get_text(acc, offset, offset + 1) != EMBEDDED:
                return acc
            index = Atspi.Hypertext.get_link_index(acc, offset)
            link = Atspi.Hypertext.get_link(acc, index) if index >= 0 else None
            inner = link.get_object(0) if link else None
            if inner is None or "Text" not in inner.get_interfaces():
                return acc
            if Atspi.Text.get_caret_offset(inner) < 0:
                return acc
            acc = inner
        except GLib.Error:
            return acc
    return acc


def inside(acc, outer):
    """¿`acc` está dentro de `outer`? (unos pocos niveles: un párrafo, un renglón)"""
    node = acc
    for _ in range(6):
        try:
            node = node.get_parent()
        except GLib.Error:
            return False
        if node is None:
            return False
        if node == outer:
            return True
    return False


def caret_of(acc):
    """Dónde está el cursor: a la izquierda de la letra que le sigue, o a la
    derecha de la anterior si está al final de la línea."""
    acc = holder(acc)
    try:
        offset = Atspi.Text.get_caret_offset(acc)
    except GLib.Error:
        return None
    if offset < 0:
        return None

    box = extents(acc, offset)
    if box:
        return {"x": box.x, "y": box.y, "h": box.height}
    if offset > 0:
        box = extents(acc, offset - 1)
        try:
            previous = Atspi.Text.get_text(acc, offset - 1, offset)
        except GLib.Error:
            previous = ""
        if box and previous != "\n":
            return {"x": box.x + box.width, "y": box.y, "h": box.height}
    return None


def popup_of(acc):
    """La esquina del popover que contiene al campo, o None si no está en
    uno. Se sube por los padres hasta la ventana."""
    node = acc
    for _ in range(60):
        try:
            node = node.get_parent()
            if node is None or node.get_role_name() in ("frame", "window", "dialog", "application"):
                return None
            if Atspi.Component.get_layer(node) == POPUP_LAYER:
                box = Atspi.Component.get_extents(node, Atspi.CoordType.WINDOW)
                return {"x": box.x, "y": box.y}
        except GLib.Error:
            return None
    return None


toolkits = {}      # pid → nombre del toolkit, para preguntarlo una vez


def toolkit_of(acc):
    try:
        pid = acc.get_process_id()
        if pid not in toolkits:
            toolkits[pid] = acc.get_toolkit_name() or ""
        return toolkits[pid]
    except GLib.Error:
        return ""


def report():
    if not active:
        return
    if focused is None:
        say({"focus": None})
        return
    try:
        pid = focused.get_process_id()
    except GLib.Error:
        say({"focus": None})
        return
    say({"focus": {"pid": pid, "pids": peers_of(pid), "toolkit": toolkit_of(focused),
                   "caret": caret_of(focused), "popup": popup_of(focused)}})


def is_text(acc):
    try:
        return acc.get_role_name() in TEXT_ROLES and "Text" in acc.get_interfaces()
    except GLib.Error:
        return False


def on_event(event):
    global focused
    acc = event.source
    try:
        if acc.get_process_id() == SHELL_PID:
            return
    except GLib.Error:
        return
    if event.type.startswith("object:state-changed:focused"):
        if event.detail1:
            focused = acc if is_text(acc) else None
        elif focused is not None and acc == focused:
            focused = None
        report()
    elif acc == focused or (focused is not None and inside(acc, focused)):
        # El cursor se movió en el campo, o en una de sus piezas (ver holder).
        report()
    elif focused is None and is_text(acc):
        # Hay apps que no avisan del foco y sí del cursor.
        focused = acc
        report()


def app_of(pid):
    """La app de accesibilidad de un proceso, o None.

    El pid de cada app se le pide al bus, no a la app: así no se le pregunta
    nada a las que no son (la shell incluida)."""
    try:
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        address = bus.call_sync("org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus", "GetAddress",
                                None, GLib.VariantType("(s)"), Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
        a11y = Gio.DBusConnection.new_for_address_sync(
            address,
            Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
            None, None)
        children = a11y.call_sync("org.a11y.atspi.Registry", "/org/a11y/atspi/accessible/root",
                                  "org.a11y.atspi.Accessible", "GetChildren", None,
                                  GLib.VariantType("(a(so))"), Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
        for index, (name, _path) in enumerate(children):
            owner = a11y.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                                   "GetConnectionUnixProcessID", GLib.Variant("(s)", (name,)),
                                   GLib.VariantType("(u)"), Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
            if same_app(owner, pid):
                return Atspi.get_desktop(0).get_child_at_index(index)
    except GLib.Error:
        pass
    return None


def find_focused(pid):
    """El campo de texto con el foco en esa app, o None. Una sola consulta
    (Collection), sin recorrer todo el árbol."""
    app = app_of(pid)
    if app is None:
        return None
    rule = Atspi.MatchRule.new(
        Atspi.StateSet.new([Atspi.StateType.FOCUSED]), Atspi.CollectionMatchType.ALL,
        None, Atspi.CollectionMatchType.NONE,
        [], Atspi.CollectionMatchType.NONE,
        [], Atspi.CollectionMatchType.NONE, False)
    try:
        matches = Atspi.Collection.get_matches(app, rule, Atspi.CollectionSortOrder.CANONICAL, 8, True)
    except GLib.Error:
        return None
    return next((acc for acc in matches if is_text(acc)), None)


def on_stdin(channel, condition):
    global active, last, focused
    if condition & (GLib.IO_HUP | GLib.IO_ERR):
        Atspi.event_quit()
        return False
    line = sys.stdin.readline()
    if not line:
        Atspi.event_quit()
        return False
    key, _, value = line.strip().partition(" ")
    if key == "active":
        state, _, pid = value.partition(" ")
        active = state == "1"
        last = None
        if active and pid.isdigit():
            try:
                stale = focused is None or not same_app(focused.get_process_id(), int(pid))
            except GLib.Error:
                stale = True
            if stale and int(pid) != SHELL_PID:
                focused = find_focused(int(pid))
        report()
    return True


def enable_accessibility():
    """Pedirle a las apps que expongan su accesibilidad.

    Chromium (Code), Firefox/Zen y Qt solo la encienden si
    `org.a11y.Status.IsEnabled` está en verdadero AL ARRANCAR. No es el modo
    lector de pantalla (ScreenReaderEnabled), que cambia cómo se comportan;
    esto solo las deja contestar.
    """
    try:
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        bus.call_sync(
            "org.a11y.Bus", "/org/a11y/bus",
            "org.freedesktop.DBus.Properties", "Set",
            GLib.Variant("(ssv)", ("org.a11y.Status", "IsEnabled", GLib.Variant("b", True))),
            None, Gio.DBusCallFlags.NONE, 2000, None,
        )
    except GLib.Error:
        pass


def main():
    enable_accessibility()
    Atspi.init()

    listener = Atspi.EventListener.new(on_event)
    listener.register("object:state-changed:focused")
    # Solo el foco y el cursor. "object:text-changed" no: lo manda cualquier
    # texto que cambie (también los de la shell, como el reloj), y para
    # armar cada aviso AT-SPI le pregunta a la app, que en Qt deja un aviso en
    # el log.
    listener.register("object:text-caret-moved")

    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()),
                      GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, on_stdin)
    Atspi.event_main()


if __name__ == "__main__":
    main()
