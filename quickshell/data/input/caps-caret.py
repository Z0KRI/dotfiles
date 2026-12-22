#!/usr/bin/env python3
"""Bloq Mayús y dónde está el cursor de TEXTO, por stdout.

Lo arranca data/input/CapsLockRepository.qml y vive lo que vive la shell.
Existe porque en Wayland la shell no tiene cómo saber ninguna de las dos
cosas:

  - Bloq Mayús: Hyprland no avisa cuando cambia. Aquí se lee la lucecita
    del teclado (/sys/class/leds/*::capslock/brightness), que el compositor
    enciende y apaga. La lee cualquiera, sin permisos, y vale para todos los
    teclados (el Magic Keyboard por Bluetooth también tiene la suya).

  - El cursor de texto (el "caret", la rayita donde escribes): solo lo sabe
    la app. Se le pregunta por accesibilidad (AT-SPI), lo mismo que usan los
    lectores de pantalla. Responden las apps GTK, Qt y Firefox/Zen; las
    terminales y Electron casi nunca. Cuando no hay respuesta, la shell pone
    el indicador junto al puntero.

Las coordenadas del cursor de texto van RELATIVAS A SU VENTANA: en Wayland
una app no sabe en qué parte de la pantalla está. La shell les suma la
posición de la ventana activa, que sí sabe Hyprland, y compara el `pid` para
no usar el cursor de una app que no es la que tienes delante.

Mensajes (stdout, una línea JSON cada uno)
------------------------------------------
    {"caps": true}                                     cambió Bloq Mayús
    {"caret": {"x":..,"y":..,"w":..,"h":..,"pid":..}}  dónde está el cursor
                                                       de texto (en su ventana)
    {"caret": null}                                    ya no hay campo de texto
                                                       con el foco
"""

import glob
import json
import sys

try:
    import gi

    gi.require_version("Atspi", "2.0")
    from gi.repository import Atspi, Gio, GLib
except (ImportError, ValueError) as error:
    print(json.dumps({"error": f"sin AT-SPI: {error}"}), flush=True)
    sys.exit(1)


def emit(message):
    try:
        print(json.dumps(message), flush=True)
    except BrokenPipeError:
        # La shell se cerró: nada que hacer aquí.
        sys.exit(0)


# ── Bloq Mayús ──────────────────────────────────────────────────────

CAPS_POLL_MS = 120          # leer la luz: barato, es un archivo de sysfs
CAPS_RESCAN_EVERY = 16      # cada ~2 s, buscar teclados nuevos (Bluetooth)

caps_files = []
caps_state = None
caps_ticks = 0


def rescan_leds():
    global caps_files
    caps_files = glob.glob("/sys/class/leds/*::capslock/brightness")


def read_caps():
    for path in caps_files:
        try:
            with open(path) as f:
                if f.read().strip() not in ("", "0"):
                    return True
        except OSError:
            pass
    return False


def poll_caps():
    global caps_state, caps_ticks
    caps_ticks += 1
    if caps_ticks % CAPS_RESCAN_EVERY == 0:
        rescan_leds()
    now = read_caps()
    if now != caps_state:
        caps_state = now
        emit({"caps": now})
    return True     # seguir llamándome


# ── El cursor de texto ─────────────────────────────────────────────

last_caret = object()   # nada todavía (distinto de None, que es "sin cursor")


def send_caret(caret):
    global last_caret
    if caret != last_caret:
        last_caret = caret
        emit({"caret": caret})


def is_focused_text(source):
    try:
        states = source.get_state_set()
        return (states.contains(Atspi.StateType.FOCUSED)
                and states.contains(Atspi.StateType.EDITABLE)
                and source.get_text_iface() is not None)
    except GLib.Error:
        return False


def caret_of(source):
    """El rectángulo del cursor de texto, relativo a su ventana, o None."""
    try:
        window = Atspi.CoordType.WINDOW
        offset = Atspi.Text.get_caret_offset(source)
        count = Atspi.Text.get_character_count(source)

        if count > 0:
            # Al final del texto no hay letra donde está el cursor: se usa
            # la anterior y se pone el cursor a su derecha.
            at = min(offset, count - 1)
            rect = Atspi.Text.get_character_extents(source, at, window)
            x = rect.x + (rect.width if offset >= count else 0)
            y, h = rect.y, rect.height
        else:
            # Campo vacío: al principio del campo.
            rect = Atspi.Component.get_extents(source, window)
            x, y, h = rect.x + 4, rect.y, rect.height

        # Algunas apps contestan ceros o basura: mejor nada.
        if h <= 0 or h > 400 or x < 0 or y < 0 or (x == 0 and y == 0):
            return None

        return {"x": x, "y": y, "w": 1, "h": h, "pid": source.get_process_id()}
    except GLib.Error:
        return None


def on_event(event):
    source = event.source
    if source is None:
        return

    if event.type.startswith("object:state-changed:focused"):
        if event.detail1 and is_focused_text(source):
            send_caret(caret_of(source))
        elif not event.detail1:
            send_caret(None)
        return

    # object:text-caret-moved: solo el del campo que tiene el foco (las
    # terminales y los registros mueven el suyo sin que estés escribiendo).
    if is_focused_text(source):
        send_caret(caret_of(source))


def enable_accessibility():
    """Pedirle a las apps que expongan su accesibilidad.

    Firefox/Zen y Qt solo la encienden si `org.a11y.Status.IsEnabled` está en
    verdadero al arrancar. No es el modo lector de pantalla
    (ScreenReaderEnabled), que cambia cómo se comportan; esto solo las deja
    contestar.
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
    listener.register("object:text-caret-moved")
    listener.register("object:state-changed:focused")

    rescan_leds()
    poll_caps()
    GLib.timeout_add(CAPS_POLL_MS, poll_caps)

    Atspi.event_main()


if __name__ == "__main__":
    main()
