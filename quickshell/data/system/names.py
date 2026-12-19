#!/usr/bin/env python3
# Genera los nombres en español que usa Ajustes (no hace falta para usar la
# shell: los .json ya vienen hechos; solo si quieres regenerarlos).
#
#   data/system/locales.json  "es_MX": ["Español (México)", "Español (México)", "México"]
#                             (nombre en su idioma, nombre en español, país)
#                             Ajustes › Idioma y región.
#   data/time/zones.json      "America/Mexico_City": ["Ciudad de México", "México", "Hora central"]
#                             (ciudad, país, nombre de la zona)
#                             Ajustes › Fecha y hora.
#
# Los datos son de CLDR (los mismos que usan macOS, iOS y Android), por medio
# de la librería babel:
#
#   python -m venv /tmp/babel && /tmp/babel/bin/pip install babel
#   /tmp/babel/bin/python data/system/names.py
#
# Los idiomas salen de /usr/share/i18n/SUPPORTED (los que glibc sabe generar)
# y las zonas de /usr/share/zoneinfo/zone.tab.

import json
import re
from pathlib import Path

from babel import Locale, UnknownLocaleError
from babel.dates import get_timezone, get_timezone_location, get_timezone_name

ROOT = Path(__file__).resolve().parent.parent
SPANISH = Locale("es")


def capitalize(text):
    return text[:1].upper() + text[1:]


def locales():
    out = {}
    for line in open("/usr/share/i18n/SUPPORTED", encoding="utf-8"):
        name, charset = line.split()
        if charset != "UTF-8":
            continue
        match = re.fullmatch(r"([a-z]{2,3})_([A-Z]{2})(\.UTF-8)?", name)
        if not match:
            continue
        code = f"{match[1]}_{match[2]}"
        if code in out:
            continue
        try:
            locale = Locale.parse(code)
        except (UnknownLocaleError, ValueError):
            continue
        native = locale.get_display_name(code)
        spanish = locale.get_display_name("es")
        region = SPANISH.territories.get(match[2])
        if native and spanish and region:
            out[code] = [capitalize(native), capitalize(spanish), region]
    return out


def zones():
    out = {}
    for line in open("/usr/share/zoneinfo/zone.tab", encoding="utf-8"):
        if line.startswith("#"):
            continue
        country, _, zone = line.split("\t")[:3]
        zone = zone.strip()
        try:
            city = get_timezone_location(zone, locale="es", return_city=True)
            generic = get_timezone_name(get_timezone(zone), "long", "generic", locale="es")
        except Exception:
            continue
        out[zone] = [city, SPANISH.territories.get(country, country), capitalize(generic)]
    out["UTC"] = ["UTC", "", "Tiempo universal coordinado"]
    return out


# Una entrada por línea y en orden: el diff se lee.
def dump(data, path):
    items = sorted(data.items())
    lines = [f"  {json.dumps(key, ensure_ascii=False)}: {json.dumps(value, ensure_ascii=False)}"
             for key, value in items]
    path.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf-8")


if __name__ == "__main__":
    dump(locales(), ROOT / "system" / "locales.json")
    dump(zones(), ROOT / "time" / "zones.json")
