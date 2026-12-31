#!/usr/bin/env python3
"""Lee los atajos de teclado que tienes configurados en Hyprland.

La fuente es el archivo de configuración y NO `hyprctl binds`, y no por
comodidad: con la configuración en Lua, Hyprland informa de cada atajo con
`dispatcher: __lua`. O sea, te dice la tecla pero no qué hace, que es
justamente lo que esta chuleta necesita. El archivo, en cambio, dice
exactamente qué hace cada uno y encima ya viene agrupado por las secciones
que tú escribiste en los comentarios.

    binds.py [ruta/a/keybindings.lua]

Saca por la salida estándar un JSON con la lista: cada atajo con sus teclas,
qué hace y a qué sección pertenece.
"""

import json
import os
import re
import sys

CONFIG = os.path.expanduser("~/.config/hypr/theme/config")
BINDS = os.path.join(CONFIG, "keybindings.lua")


# ── lo que dice cada despachador, en cristiano ───────────────────────────
#
# Lo que no esté sale con su nombre tal cual, que ya dice bastante. Las claves
# son el camino que se escribe en el archivo (hl.dsp.window.close → window.close).
VERBOS = {
    "window.close": "Cerrar la ventana",
    "window.fullscreen": "Pantalla completa",
    "window.float": "Flotar o anclar la ventana",
    "window.move": "Mover la ventana",
    "window.resize": "Redimensionar la ventana",
    "window.swap": "Intercambiar la ventana",
    "window.pseudo": "Modo pseudo",
    "window.pin": "Fijar la ventana",
    "window.drag": "Arrastrar la ventana",
    "window.set_prop": "Cambiar una propiedad de la ventana",
    "workspace.toggle_special": "Espacio especial",
    "focus": "Cambiar el foco",
    "layout": "Cambiar la disposición",
    "exit": "Cerrar la sesión",
    "kill": "Matar una ventana",
    "exec_cmd": "",  # se resuelve con el propio comando
}

# Las funciones que escribiste tú: el nombre ya dice qué hacen, pero una frase
# se lee mejor que un identificador en inglés.
FUNCIONES = {
    "closeWindow": "Cerrar la ventana",
    "maximizeOnFreeWorkspace": "Pantalla completa en un espacio libre",
    "flotarYCentrarActiva": "Flotar y centrar la ventana",
}

# Cómo se llama cada programa de programs.lua de cara a ti. La clave es el
# NOMBRE de la variable, no el comando: el día que cambies de terminal o de
# explorador, la chuleta no se entera y sigue diciendo lo correcto.
PROGRAMAS = {
    "terminal": "La terminal",
    "fileManager": "El explorador de archivos",
    "menu": "Spotlight",
    "clipboard": "El portapapeles",
    "mission": "Mission Control",
    "missionOpen": "Mission Control",
    "missionClose": "Cerrar Mission Control",
    "settings": "Ajustes",
    "launchpad": "Spotlight · Aplicaciones",
    "capture": "Capturar",
    "brightness": "El brillo",
    "media": "La música",
    "shortcuts": "Esta chuleta",
    "lock": "Bloquear la pantalla",
}

# Lo que no sale de programs.lua: comandos escritos a mano.
COMANDOS = {
    "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+": "Subir el volumen",
    "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-": "Bajar el volumen",
    "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle": "Silenciar el audio",
    "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle": "Silenciar el micrófono",
}

# Los atajos que van directo a la shell: hl.dsp.global("quickshell:<nombre>"),
# que recibe un GlobalShortcut con ese `name` en quickshell/modules. Sin
# arrancar `qs ipc call` (55-80 ms por pulsación en una máquina modesta).
# Cada nombre con su frase y su detalle; None es "no lo enseñes": el aviso de
# ⌘ (el impulso al interactuar) no es un atajo que te interese ver.
#
# OJO: el nombre vive en tres sitios (keybindings.lua, el GlobalShortcut y
# aquí). `./install.sh --check` revisa que coincidan.
GLOBALES = {
    "quickshell:launcher": ("Spotlight", ""),
    "quickshell:launcher-apps": ("Spotlight · Aplicaciones", ""),
    "quickshell:clipboard": ("El portapapeles", ""),
    "quickshell:mission": ("Mission Control", ""),
    "quickshell:mission-open": ("Mission Control", ""),
    "quickshell:mission-close": ("Cerrar Mission Control", ""),
    "quickshell:settings": ("Ajustes", ""),
    "quickshell:shortcuts": ("Esta chuleta", ""),
    "quickshell:warmup": None,
}

# El argumento de los que llevan uno, en cristiano.
ARGUMENTOS = {
    "screen": "toda la pantalla",
    "region": "una parte",
    "color": "un color",
    "up": "subir",
    "down": "bajar",
    "playPause": "reproducir o pausar",
    "next": "siguiente",
    "previous": "anterior",
}

# Las teclas que no se llaman como se ven.
TECLAS = {
    "RETURN": "Entrar",
    "SPACE": "Espacio",
    "ESCAPE": "Esc",
    "MINUS": "−",
    "PLUS": "+",
    "COMMA": ",",
    "PERIOD": ".",
    "SLASH": "/",
    "TAB": "Tab",
    "LEFT": "←",
    "RIGHT": "→",
    "UP": "↑",
    "DOWN": "↓",
    "MOUSE_UP": "Rueda ↑",
    "MOUSE_DOWN": "Rueda ↓",
    "MOUSE:272": "Clic izq.",
    "MOUSE:273": "Clic der.",
    "XF86AUDIORAISEVOLUME": "Subir volumen",
    "XF86AUDIOLOWERVOLUME": "Bajar volumen",
    "XF86AUDIOMUTE": "Silenciar",
    "XF86AUDIOMICMUTE": "Silenciar el micrófono",
    "XF86MONBRIGHTNESSUP": "Subir brillo",
    "XF86MONBRIGHTNESSDOWN": "Bajar brillo",
    "XF86LAUNCHA": "F3",
    "XF86LAUNCHB": "F4",
    "XF86SEARCH": "Buscar",
    "XF86AUDIOPLAY": "Reproducir",
    "XF86AUDIOPAUSE": "Pausa",
    "XF86AUDIONEXT": "Siguiente",
    "XF86AUDIOPREV": "Anterior",
}

MODIFICADORES = ("SUPER", "CONTROL", "CTRL", "SHIFT", "ALT")

# ── los patrones ─────────────────────────────────────────────────────────
#
# Anclados al final (el `$`) a propósito: sin eso, una línea como
# `local x = "a" .. y .. "b"` se quedaba solo con el primer trozo.
RE_SECCION = re.compile(r"^-{4,}(.*)$")
RE_CADENA = re.compile(r'^\s*(?:local\s+)?([A-Za-z_][\w.]*)\s*=\s*"([^"]*)"\s*(?:--.*)?$')
RE_ALIAS = re.compile(r"^\s*(?:local\s+)?([A-Za-z_][\w.]*)\s*=\s*([A-Za-z_][\w.]*)\s*(?:--.*)?$")
RE_BIND = re.compile(r"hl\.bind\s*\(\s*(.+)$")
RE_FUNCION = re.compile(r"^\s*local\s+function\s+(\w+)")
RE_FOR = re.compile(r"^\s*for\s+(\w+)\s*=\s*(\S+)\s*,\s*(\S+)\s*do")
RE_DSP = re.compile(r"hl\.dsp\.([\w.]+)")


def leer(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


def variables(carpeta):
    """Las cadenas con nombre, para poder reconstruir lo que atan los binds.

    De `programs.lua` salen `M.menu`, `M.terminal`… y de `keybindings.lua`,
    `mainMod`. Se guardan con y sin prefijo (`M.menu` y `menu`) porque el
    archivo de atajos las pide como `p.menu`.
    """
    vals = {}

    for ruta in (os.path.join(carpeta, "programs.lua"),
                 os.path.join(carpeta, "keybindings.lua")):
        for linea in leer(ruta).split("\n"):
            m = RE_CADENA.match(linea)
            if m:
                nombre, valor = m.group(1), m.group(2)
                vals[nombre] = valor
                vals[nombre.split(".")[-1]] = valor
                continue

            # `local mainMod = p.mainMod`
            m = RE_ALIAS.match(linea)
            if m:
                destino = vals.get(m.group(2)) or vals.get(m.group(2).split(".")[-1])
                if destino is not None:
                    vals[m.group(1)] = destino

    return vals


def resolver(expr, vals, bucle=None):
    """Convierte una expresión Lua de cadenas en el texto que produce.

    Entiende lo que usa el archivo: literales, nombres y concatenaciones con
    `..`. Si algo no se puede resolver, se queda su nombre, que al menos dice
    de qué se trata.
    """
    partes = []

    for trozo in expr.split(".."):
        trozo = trozo.strip()

        if not trozo:
            continue

        if trozo.startswith('"') and trozo.endswith('"'):
            partes.append(trozo[1:-1])
            continue

        if bucle and trozo in bucle:
            partes.append(str(bucle[trozo]))
            continue

        # Dentro de una tabla: `{ workspace = i }` con i valiendo 3.
        if bucle and any(re.search(r"\b%s\b" % v, trozo) for v in bucle):
            for nombre, valor in bucle.items():
                trozo = re.sub(r"\b%s\b" % nombre, str(valor), trozo)
            partes.append(trozo)
            continue

        valor = vals.get(trozo)
        if valor is None:
            valor = vals.get(trozo.split(".")[-1])

        partes.append(valor if valor is not None else trozo)

    return "".join(partes)


def partir(expr):
    """Corta los argumentos de `hl.bind(...)` por las comas de primer nivel.

    No sirve `split(",")`: los argumentos llevan tablas y llamadas con sus
    propias comas dentro. Hay que contar paréntesis y llaves, y saltarse las
    comas que vayan dentro de una cadena.
    """
    partes = []
    hondo = 0
    comilla = False
    actual = ""

    for c in expr:
        if comilla:
            actual += c
            if c == '"':
                comilla = False
            continue

        if c == '"':
            comilla = True
            actual += c
        elif c in "({[":
            hondo += 1
            actual += c
        elif c in ")}]":
            if hondo == 0:  # el paréntesis que cierra el propio hl.bind
                break
            hondo -= 1
            actual += c
        elif c == "," and hondo == 0:
            partes.append(actual.strip())
            actual = ""
        else:
            actual += c

    if actual.strip():
        partes.append(actual.strip())

    return partes


def teclas(combo):
    """"SUPER + SHIFT + V" → ["SUPER", "SHIFT", "V"], ya presentable."""
    # Un interruptor, no teclas: "switch:on:Lid Switch" es cerrar la tapa.
    if combo.lower().startswith("switch:"):
        partes = combo.split(":")
        estado = partes[1].lower() if len(partes) > 2 else ""
        nombre = partes[-1].strip()
        if nombre.lower() == "lid switch":
            return {"on": ["Cerrar la tapa"], "off": ["Abrir la tapa"]}.get(estado, ["La tapa"])
        return [nombre]

    salida = []

    for parte in combo.split("+"):
        parte = parte.strip()
        if not parte:
            # El "+" como TECLA: "SUPER + plus" ya viene resuelto, pero
            # "SUPER + +" partiría en vacíos. Se recupera aquí.
            salida.append("+")
            continue

        arriba = parte.upper()

        if arriba in MODIFICADORES:
            salida.append("CTRL" if arriba == "CONTROL" else arriba)
            continue

        if arriba in TECLAS:
            salida.append(TECLAS[arriba])
            continue

        # Una sola letra o un número van en mayúscula; lo demás, capitalizado.
        salida.append(arriba if len(parte) == 1 else parte.capitalize())

    return salida


def detalle(args):
    """Lo que distingue un atajo de su hermano: `left`, `togglesplit`, el 3…

    De `{ workspace = "m-1" }` sale `m-1`; de `("togglesplit")`, togglesplit.
    Sin eso, las cuatro flechas del foco dirían las cuatro lo mismo.
    """
    args = args.strip()

    if not args:
        return ""

    # Una tabla: se queda con los valores, no con los nombres de los campos.
    campos = re.findall(r"(\w+)\s*=\s*([^,}]+)", args)
    if campos:
        valores = []
        for nombre, valor in campos:
            valor = valor.strip().strip('"')
            # `relative = true` es cómo se mide, no qué hace.
            if nombre in ("relative", "action") and valor in ("true", "false"):
                continue
            valores.append(valor)
        return " ".join(valores)

    return args.strip('"')


def describir(accion, vals, cuerpos, bucle=None):
    """De lo que ata el bind a una frase y su detalle.

    None si el atajo no se enseña (ver GLOBALES).
    """
    accion = accion.strip()
    nombre = accion.split("(")[0].strip()

    # Una función tuya, con nombre o anónima.
    if nombre in FUNCIONES:
        return FUNCIONES[nombre], ""

    if nombre in cuerpos or accion.startswith("function"):
        cuerpo = cuerpos.get(nombre, accion)

        # Lo primero que despacha dice lo que hace.
        m = RE_DSP.search(cuerpo)
        if m:
            camino = m.group(1)
            return VERBOS.get(camino, camino.replace(".", " ").replace("_", " ")), ""

        # Y si no despacha nada (llama a otro módulo tuyo), se busca a quién
        # llama: `float_rules.flotarYCentrarActiva()`.
        for llamada in re.findall(r"[.:](\w+)\s*\(", cuerpo):
            if llamada in FUNCIONES:
                return FUNCIONES[llamada], ""

        return nombre, ""

    m = RE_DSP.search(accion)
    if not m:
        return accion, ""

    camino = m.group(1)
    dentro = accion[m.end():]
    args = dentro[dentro.find("(") + 1:] if "(" in dentro else ""

    if camino == "global":
        nombre = re.search(r'"([^"]+)"', args)
        nombre = nombre.group(1) if nombre else args.rstrip(")").strip()
        if nombre in GLOBALES:
            return GLOBALES[nombre]
        # Uno que no está en la tabla: al menos que se vea cuál es.
        return "Atajo de la shell", nombre.split(":")[-1]

    if camino == "exec_cmd":
        crudo = args.rstrip(")").strip()

        # Primero por el NOMBRE del programa (p.capture, p.menu…): así la
        # frase no depende de qué comando sea hoy.
        for ref in re.findall(r"\b\w+\.(\w+)\b", crudo):
            if ref in PROGRAMAS:
                # Lo que se le concatena es su argumento: p.capture .. " screen".
                extra = ""
                for trozo in crudo.split(".."):
                    trozo = trozo.strip()
                    if trozo.startswith('"') and trozo.endswith('"'):
                        extra = trozo[1:-1].strip()
                return PROGRAMAS[ref], ARGUMENTOS.get(extra, extra)

        comando = resolver(crudo, vals, bucle).strip()
        if comando in COMANDOS:
            return COMANDOS[comando], ""
        return comando, ""

    verbo = VERBOS.get(camino, camino.replace(".", " ").replace("_", " "))
    resuelto = resolver(args.rstrip(")"), vals, bucle) if '"' not in args else args.rstrip(")")
    return verbo, detalle(resuelto)


def recorrer(ruta):
    carpeta = os.path.dirname(os.path.abspath(ruta))
    vals = variables(carpeta)
    lineas = leer(ruta).split("\n")

    # Los cuerpos de tus funciones con nombre, para saber qué despachan.
    cuerpos = {}
    actual = None
    for linea in lineas:
        m = RE_FUNCION.match(linea)
        if m:
            actual = m.group(1)
            cuerpos[actual] = ""
            continue
        if actual is not None:
            cuerpos[actual] += linea + "\n"
            if linea.strip() == "end":
                actual = None

    salida = []
    seccion = "General"
    bucle = None

    # Un hl.bind puede ocupar varias líneas —una tabla larga, o una función
    # anónima entera—, así que se junta hasta que los paréntesis cuadren.
    pendiente = ""

    for linea in lineas:
        limpia = linea.strip()

        if pendiente:
            pendiente += " " + limpia
        else:
            # Los títulos que escribiste: ---- ASÍ ---- o ---- ASÍ.
            #
            # Hacen falta cuatro guiones: con dos, cualquier comentario del
            # archivo pasaría por título. Y una línea de solo guiones es un
            # separador, no un título: al quitárselos no queda nada.
            m = RE_SECCION.match(limpia)
            if m:
                titulo = m.group(1).strip("- ").strip()
                if titulo:
                    seccion = titulo
                continue

            # Un bucle que ata varios atajos de golpe (los 10 espacios).
            m = RE_FOR.match(linea)
            if m:
                desde = int(m.group(2)) if m.group(2).isdigit() else 1
                hasta = int(m.group(3)) if m.group(3).isdigit() else 0
                bucle = {"var": m.group(1), "desde": desde, "hasta": hasta, "alias": {}}
                continue

            if bucle and limpia == "end":
                bucle = None
                continue

            # Dentro del bucle: `local key = i % 10`, el alias con el que ata.
            if bucle:
                m = re.match(r"^\s*local\s+(\w+)\s*=\s*(.+)$", linea)
                if m and bucle["var"] in m.group(2):
                    bucle["alias"][m.group(1)] = m.group(2).strip()

            m = RE_BIND.search(linea)
            if not m:
                continue
            pendiente = m.group(1)

        # ¿Ya cerró? Se cuenta desde el paréntesis del propio hl.bind.
        if pendiente.count("(") + 1 > pendiente.count(")"):
            continue

        partes = partir(pendiente)
        pendiente = ""

        if len(partes) < 2:
            continue

        # Un bucle produce un atajo por vuelta; lo demás, uno solo.
        vueltas = range(bucle["desde"], bucle["hasta"] + 1) if bucle else [None]

        for i in vueltas:
            contexto = None
            if bucle and i is not None:
                contexto = {bucle["var"]: i}
                for alias, expr in bucle["alias"].items():
                    # `i % 10`: el 10 mapea al 0.
                    contexto[alias] = i % 10 if "%" in expr else i

            combo = resolver(partes[0], vals, contexto)
            descrito = describir(partes[1], vals, cuerpos, contexto)

            if descrito is None or not combo.strip():
                continue

            frase, extra = descrito

            salida.append({
                "teclas": teclas(combo),
                "combo": combo.strip(),
                "accion": frase.strip(),
                "detalle": extra.strip(),
                "seccion": seccion,
            })

    return salida


def main():
    ruta = sys.argv[1] if len(sys.argv) > 1 else BINDS
    atajos = recorrer(ruta)
    print(json.dumps({"total": len(atajos), "atajos": atajos}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
