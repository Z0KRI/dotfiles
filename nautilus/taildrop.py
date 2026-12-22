# Nautilus: clic derecho › "Enviar con Tailscale…"
#
# Una extensión de nautilus-python (paquete python-nautilus). Nautilus carga
# los .py de ~/.local/share/nautilus-python/extensions/ al arrancar; este
# archivo llega ahí como enlace (./install.sh --taildrop) y para que lo tome
# hay que cerrar Nautilus del todo: nautilus -q
#
# No manda nada por su cuenta: le pasa las rutas a la shell por IPC y la isla
# se abre con tus dispositivos para que elijas a quién. Así el envío, el
# progreso y los avisos son los mismos que al arrastrar a la isla.
#
#   qs ipc call taildrop send "<ruta>\n<ruta>…"
#
# Sirve con archivos y con carpetas: las carpetas viajan comprimidas y del
# otro lado se descomprimen solas (quickshell/data/taildrop/taildrop-send.sh).
# No aparece con lo que está en otra máquina (sftp://, smb://): no tiene ruta
# local que pasarle.

import subprocess

import gi

# La versión de la API de extensiones cambia con Nautilus: 4.0 hasta el 48,
# 4.1 desde el 49. nautilus-python ya cargó la que corresponde antes de leer
# este archivo, y pedir otra distinta truena ("already loaded with version
# 4.1"). Se pide la nueva y, si no es esa, la anterior. Lo que usamos aquí
# (MenuProvider y MenuItem) es igual en las dos.
try:
    gi.require_version("Nautilus", "4.1")
except ValueError:
    gi.require_version("Nautilus", "4.0")

from gi.repository import GObject, Nautilus  # noqa: E402


class TaildropMenu(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, files):
        paths = []
        for file in files:
            if file.get_uri_scheme() != "file":
                return []
            location = file.get_location()
            path = location.get_path() if location else None
            if not path:
                return []
            paths.append(path)

        if not paths:
            return []

        item = Nautilus.MenuItem(
            name="Taildrop::send",
            label="Enviar con Tailscale…",
            tip="Elige en la isla a cuál de tus dispositivos mandarlo",
        )
        item.connect("activate", self._send, paths)
        return [item]

    def _send(self, _item, paths):
        # Suelto (no espera a que termine): si la shell no está corriendo,
        # qs falla solo y Nautilus sigue como si nada.
        subprocess.Popen(
            ["qs", "ipc", "call", "taildrop", "send", "\n".join(paths)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
