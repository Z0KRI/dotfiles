#!/usr/bin/python3 -I
"""Hasta dónde se carga la batería, en las MacBook cuyo tope vive en el chip de
Apple (el SMC, clave BCLM) y Linux no ofrece charge_control_end_threshold.

    charge-limit read      dice el tope que hay
    charge-limit 80        deja de cargar en 80 % (de 20 a 100)
    charge-limit 100       sin tope, como de fábrica
    charge-limit test      comprueba que funciona y lo deja como estaba

./install.sh lo copia a /usr/local/lib/dotfiles/charge-limit (de root) y la
shell lo llama con pkexec (data/power/BatteryInfoRepository). El último tope
queda escrito en /var/lib/dotfiles/charge-limit para que la shell lo lea sin
ser root.

El tope lo guarda y lo aplica el propio chip, también al reiniciar. Este
programa solo toca esa clave. Mientras habla con el chip descarga el
controlador applesmc, para que no hablen los dos a la vez, y al terminar lo
vuelve a cargar: no depende de la versión del kernel.

La conversación con el chip es la misma que usa Linux en
drivers/hwmon/applesmc.c. Idea: github.com/jtbrough/macbook-charge-limit (MIT).
"""

import fcntl
import os
import signal
import subprocess
import sys
import time

DATOS, ORDENES = 0x300, 0x304
LISTO, CERRADO, OCUPADO = 0x01, 0x02, 0x04
LEER, ESCRIBIR = 0x10, 0x11
CLAVE = b"BCLM"
BAT = "/sys/class/power_supply/BAT0/"
APUNTE = "/var/lib/dotfiles/charge-limit"

# Solo los equipos donde se probó. Para sumar otro: `charge-limit test`.
MODELOS = ("MacBook10,1",)
SENALES = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)


class Fallo(Exception):
    pass


def di(texto):
    try:
        print(texto, flush=True)
    except OSError:
        pass  # se cerró la salida (p. ej. `| tee`): lo importante es seguir


def lee(ruta):
    with open(ruta) as f:
        return f.read().strip()


class Chip:
    """El protocolo del SMC, puerto a puerto."""

    def __init__(self):
        self.fd = os.open("/dev/port", os.O_RDWR | os.O_CLOEXEC)

    def cerrar(self):
        os.close(self.fd)

    def entra(self, puerto):
        return os.pread(self.fd, 1, puerto)[0]

    def sale(self, puerto, byte):
        os.pwrite(self.fd, bytes([byte]), puerto)

    def espera(self, valor, mascara):
        us = 8
        for i in range(24):
            if self.entra(ORDENES) & mascara == valor:
                return
            time.sleep(us / 1e6)
            if i > 9:
                us *= 2
        raise Fallo("el chip no respondió a tiempo")

    def orden(self, orden):
        self.espera(0, CERRADO)
        self.sale(ORDENES, orden)

    def byte(self, byte):
        self.espera(0, CERRADO)
        self.espera(OCUPADO, OCUPADO)
        self.sale(DATOS, byte)

    def empezar(self, orden):
        try:
            self.espera(0, OCUPADO)
        except Fallo:  # quedó a medias de otra conversación: se la termina
            self.orden(LEER)
            self.espera(0, OCUPADO)
        self.orden(orden)
        for letra in CLAVE:
            self.byte(letra)
        self.byte(1)  # la clave ocupa un byte

    def leer(self):
        self.empezar(LEER)
        self.espera(LISTO | OCUPADO, LISTO | OCUPADO)
        valor = self.entra(DATOS)
        for _ in range(16):
            time.sleep(8e-6)
            if not self.entra(ORDENES) & LISTO:
                break
            self.entra(DATOS)
        self.espera(0, OCUPADO)
        return valor

    def escribir(self, valor):
        self.empezar(ESCRIBIR)
        self.byte(valor)
        self.espera(0, OCUPADO)


def insistir(accion, veces=5):
    for i in range(veces):
        try:
            return accion()
        except Fallo:
            if i == veces - 1:
                raise
            time.sleep(0.2)


def con_el_chip(accion):
    """Hace `accion(chip)` a solas con el chip. No se deja interrumpir."""
    antes = {s: signal.signal(s, signal.SIG_IGN) for s in SENALES}
    cargado = os.path.isdir("/sys/module/applesmc")
    try:
        if cargado and subprocess.run(["/usr/bin/modprobe", "-r", "applesmc"]).returncode:
            raise Fallo("no pude apartar el controlador applesmc; no toqué nada")
        chip = Chip()
        try:
            return accion(chip)
        finally:
            chip.cerrar()
    finally:
        if cargado and subprocess.run(["/usr/bin/modprobe", "applesmc"]).returncode:
            di("✗ no volvió a cargar applesmc; con reiniciar vuelve solo")
        for s, manejador in antes.items():
            signal.signal(s, manejador)


def apuntar(tope):
    os.makedirs(os.path.dirname(APUNTE), mode=0o755, exist_ok=True)
    nuevo = APUNTE + ".nuevo"
    with open(nuevo, "w") as f:
        f.write(f"{tope}\n")
    os.chmod(nuevo, 0o644)
    os.replace(nuevo, APUNTE)


def leer():
    tope = con_el_chip(lambda chip: insistir(chip.leer))
    apuntar(tope)
    return tope


def poner(tope):
    if not 20 <= tope <= 100:
        raise Fallo("el tope va de 20 a 100")

    def accion(chip):
        def una_vez():
            chip.escribir(tope)
            if chip.leer() != tope:
                raise Fallo("el chip no guardó el tope")
        insistir(una_vez)
    con_el_chip(accion)
    apuntar(tope)


# ── La prueba ───────────────────────────────────────────────

def estado():
    enchufada = lee("/sys/class/power_supply/ADP1/online") == "1"
    return enchufada, lee(BAT + "status"), int(lee(BAT + "current_now")) // 1000


def hasta(condicion, segundos):
    """Espera a que se cumpla en 3 lecturas seguidas."""
    seguidas, fin = 0, time.monotonic() + segundos
    while time.monotonic() < fin:
        time.sleep(2)
        enchufada, que, ma = estado()
        if not enchufada:
            raise Fallo("se desconectó el cargador; la prueba no vale")
        seguidas = seguidas + 1 if condicion(que, ma) else 0
        if seguidas == 3:
            return True
    return False


def probar():
    enchufada, que, ma = estado()
    if not enchufada or que != "Charging" or ma < 200:
        raise Fallo("conecta el cargador y espera a que esté cargando")
    carga = int(lee(BAT + "charge_now")) * 100 // int(lee(BAT + "charge_full"))
    if not 30 <= carga <= 90:
        raise Fallo(f"la batería va en {carga} %; hace falta entre 30 y 90")

    def cortar(*_):
        raise KeyboardInterrupt
    for s in SENALES:
        signal.signal(s, cortar)

    corto = volvio = False
    antes = 100
    try:
        antes = leer()
        di(f"· tope de ahora: {antes} %")
        di(f"· batería en {carga} %, cargando a {ma} mA")
        poner(carga - 8)
        di(f"· tope en {carga - 8} %: debería dejar de cargar…")
        corto = hasta(lambda q, m: q != "Discharging" and m < 50, 40)
        di("· ahora: {1}, {2} mA".format(*estado()))
    finally:
        for s in SENALES:
            signal.signal(s, signal.SIG_IGN)
        poner(100)
        di("· tope de vuelta en 100 %")
        for s in SENALES:
            signal.signal(s, cortar)
    try:
        if corto:
            volvio = hasta(lambda q, m: q == "Charging" and m > 100, 40)
            di("· ahora: {1}, {2} mA".format(*estado()))
    finally:
        if antes != 100:
            poner(antes)
    if corto and volvio:
        di("✓ FUNCIONA: dejó de cargar con el tope y volvió a cargar sin él")
        return 0
    di("✗ dejó de cargar pero no volvió a cargar" if corto else "✗ el tope no detuvo la carga")
    return 1


def main():
    if len(sys.argv) != 2 or not (sys.argv[1] in ("read", "test") or sys.argv[1].isdecimal()):
        print(__doc__)
        return 2
    if os.geteuid():
        raise Fallo("hace falta ser root")
    if lee("/sys/class/dmi/id/product_name") not in MODELOS:
        raise Fallo("este equipo no está en la lista de los probados")
    candado = open("/run/dotfiles-charge-limit.lock", "w")
    try:
        fcntl.flock(candado, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        raise Fallo("ya se está ejecutando")

    if sys.argv[1] == "test":
        return probar()
    if sys.argv[1] == "read":
        di(f"tope: {leer()} %")
    else:
        poner(int(sys.argv[1]))
        di(f"✓ tope en {int(sys.argv[1])} %")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Fallo as e:
        print("✗", e, file=sys.stderr)
        sys.exit(1)
    except KeyboardInterrupt:
        sys.exit(130)
