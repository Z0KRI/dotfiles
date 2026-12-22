#!/usr/bin/env python3
"""El uso de tus CLI de IA (Claude Code, Codex, Gemini), por stdout.

Lo corre data/ai/AiUsageRepository.qml cada pocos minutos: imprime UNA línea
de JSON y termina. La shell enseña un anillo por cada CLI que venga aquí
(modules/usage).

Un CLI solo sale si las dos cosas son ciertas:
  - está instalado (su comando está en el PATH), y
  - tiene sesión iniciada (existe su archivo de credenciales).

Y solo se dibuja si además se pudo leer su uso (`limits` no vacío).

Qué imprime
-----------
    {"clis": [
      {"id": "claude", "name": "Claude Code", "mark": "C",
       "limits": [
         {"label": "Sesión actual", "percent": 73, "resetsAt": 1797990000},
         {"label": "Semana · todos los modelos", "percent": 7, "resetsAt": ...}
       ]}
    ]}

  percent    0–100, cuánto llevas usado de ese límite
  resetsAt   cuándo se reinicia, en segundos desde 1970 (UTC); null si no
             se sabe

`--demo` imprime datos de ejemplo de los tres, sin mirar nada: para ver la
tira sin tener los CLI (`qs ipc call usage demo`).

PENDIENTE: leer el uso de verdad. Cada `limits_*` de abajo devuelve [] hasta
que se compruebe, en una máquina con sesión, de dónde saca cada CLI sus
números. Mientras tanto la tira solo se ve en modo demo.
"""

import json
import os
import shutil
import sys
import time

HOME = os.path.expanduser("~")


def has_session(command, credentials):
    """¿Instalado y con sesión? El comando en el PATH y su archivo de
    credenciales con algo dentro."""
    if shutil.which(command) is None:
        return False
    path = os.path.join(HOME, credentials)
    try:
        return os.path.getsize(path) > 2
    except OSError:
        return False


# ── De dónde sale el uso de cada uno ────────────────────────────────
#
# Cada función devuelve la lista de límites ([{label, percent, resetsAt}]) o
# [] si no se pudo. Nunca lanza: un CLI que falla no tumba a los demás.

def limits_claude():
    # PENDIENTE (ver cabecera).
    return []


def limits_codex():
    # PENDIENTE (ver cabecera).
    return []


def limits_gemini():
    # PENDIENTE (ver cabecera).
    return []


CLIS = [
    # id, nombre, marca del anillo, comando, credenciales (desde ~), lector
    ("claude", "Claude Code", "C", "claude", ".claude/.credentials.json", limits_claude),
    ("codex", "Codex CLI", "Cx", "codex", ".codex/auth.json", limits_codex),
    ("gemini", "Gemini CLI", "G", "gemini", ".gemini/oauth_creds.json", limits_gemini),
]


def demo():
    now = int(time.time())
    hour = 3600
    return [
        {"id": "claude", "name": "Claude Code", "mark": "C", "limits": [
            {"label": "Sesión actual", "percent": 73, "resetsAt": now + 51 * 60},
            {"label": "Semana · todos los modelos", "percent": 7, "resetsAt": now + 30 * hour},
            {"label": "Semana · Opus", "percent": 4, "resetsAt": now + 30 * hour},
        ]},
        {"id": "codex", "name": "Codex CLI", "mark": "Cx", "limits": [
            {"label": "Límite de 5 horas", "percent": 21, "resetsAt": now + 3 * hour},
            {"label": "Límite semanal", "percent": 12, "resetsAt": now + 100 * hour},
        ]},
        {"id": "gemini", "name": "Gemini CLI", "mark": "G", "limits": [
            {"label": "Pro · hoy", "percent": 52, "resetsAt": now + 9 * hour},
            {"label": "Flash · hoy", "percent": 9, "resetsAt": now + 9 * hour},
        ]},
    ]


def real():
    out = []
    for cli_id, name, mark, command, credentials, reader in CLIS:
        if not has_session(command, credentials):
            continue
        try:
            limits = reader() or []
        except Exception:  # un lector roto no tumba a los demás
            limits = []
        out.append({"id": cli_id, "name": name, "mark": mark, "limits": limits})
    return out


def main():
    clis = demo() if "--demo" in sys.argv[1:] else real()
    print(json.dumps({"clis": clis}), flush=True)


if __name__ == "__main__":
    main()
