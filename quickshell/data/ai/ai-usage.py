#!/usr/bin/env python3
"""El uso de tus CLI de IA (Claude Code, Codex, Gemini), por stdout.

Lo corre data/ai/AiUsageRepository.qml cada pocos minutos: imprime UNA línea
de JSON y termina. La shell enseña un anillo por cada CLI que venga aquí
(modules/usage).

Un CLI solo sale si las dos cosas son ciertas:
  - está instalado (su comando está en el PATH o en USER_BINS), y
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

De dónde sale cada dato
-----------------------
  Claude Code  De https://api.anthropic.com/api/oauth/usage, lo mismo que
               consulta su comando /usage, con la sesión que el CLI guarda en
               ~/.claude/.credentials.json. El token solo viaja ahí. No se
               renueva aquí: eso cambia también el token de renovación y
               podría cerrarle la sesión al CLI. Si caducó, no hay datos
               hasta que uses Claude Code, que lo renueva solo.
               Su tope de consultas es bajo (responde 429 y cuánto esperar):
               por eso la última lectura se guarda, ver `cached`.
  Codex CLI    De https://chatgpt.com/backend-api/wham/usage, lo que consulta
               el propio CLI, con la sesión de ~/.codex/auth.json. Con una
               clave de API en vez de cuenta no hay límites que leer.
  Gemini CLI   De cloudcode-pa.googleapis.com (loadCodeAssist da el proyecto
               y retrieveUserQuota lo que queda por modelo), con la sesión de
               ~/.gemini/oauth_creds.json, que dura una hora: sin usar el CLI
               deja de haber datos.

Claude Code está comprobado contra su /usage. Codex y Gemini se escribieron
leyendo su código fuente (dic. 2026), sin una cuenta con qué probarlos.
"""

import json
import os
import shutil
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime

HOME = os.path.expanduser("~")

# Dónde dejan su comando los instaladores que no usan pacman. Al encender, la
# shell la arranca la sesión, con un PATH corto (/usr/local/bin:/usr/bin): el de
# tu terminal lo arma zsh, y ahí no se ha leído. Sin esto, la tira solo salía si
# reiniciabas la shell desde una terminal.
USER_BINS = [os.path.join(HOME, folder)
             for folder in (".local/bin", ".npm-global/bin", ".bun/bin")]

CLAUDE_USAGE = "https://api.anthropic.com/api/oauth/usage"
CODEX_USAGE = "https://chatgpt.com/backend-api/wham/usage"
GEMINI_API = "https://cloudcode-pa.googleapis.com/v1internal:"

# La última lectura buena. En la RAM: sobrevive a recargar la shell, no a
# apagar. Solo lleva porcentajes y fechas, nunca el token.
CACHE = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or os.path.join(HOME, ".cache"),
                     "z0-ai-usage.json")
FRESH = 60         # segundos en que ni se vuelve a preguntar
KEEP = 30 * 60     # cuánto sirve la última si no se puede leer otra

TIMEOUT = 6  # segundos: sin red, mejor quedarse sin datos que colgarse


def has_session(command, credentials):
    """¿Instalado y con sesión? El comando en el PATH (o en USER_BINS) y su
    archivo de credenciales con algo dentro."""
    folders = [os.environ.get("PATH", os.defpath), *USER_BINS]
    if shutil.which(command, path=os.pathsep.join(folders)) is None:
        return False
    path = os.path.join(HOME, credentials)
    try:
        return os.path.getsize(path) > 2
    except OSError:
        return False


# ── De dónde sale el uso de cada uno ────────────────────────────────
#
# Cada función devuelve la lista de límites ([{label, percent, resetsAt}]) o
# [] si no se pudo. Si algo lanza, real() lo atrapa: un CLI que falla no
# tumba a los demás.

class NoRedirect(urllib.request.HTTPRedirectHandler):
    """urllib reenvía la cabecera Authorization al seguir una redirección,
    aunque sea a otro servidor. No se sigue ninguna: el token no sale de ahí."""

    def redirect_request(self, *args, **kwargs):
        return None


def session_of(path):
    """El JSON de credenciales de un CLI."""
    with open(os.path.join(HOME, path), encoding="utf-8") as f:
        return json.load(f)


def ask(url, token, headers=None, body=None):
    """Pregunta con la sesión del CLI y devuelve el JSON. Con `body`, POST."""
    request = urllib.request.Request(
        url,
        data=None if body is None else json.dumps(body).encode(),
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json",
                 "User-Agent": "ai-usage", **(headers or {})})
    with urllib.request.build_opener(NoRedirect).open(request, timeout=TIMEOUT) as reply:
        return json.load(reply)


def cached(cli_id, reader):
    """Lo que devuelva `reader`, sin preguntar de más: si lo último es de hace
    un momento, o el servidor pidió esperar, se usa lo guardado. También si
    falla, mientras no sea viejo: un tropiezo de la red no quita el anillo."""
    try:
        with open(CACHE, encoding="utf-8") as f:
            store = json.load(f)
        entry = dict(store.get(cli_id) or {})
    except (OSError, ValueError, AttributeError, TypeError):
        store, entry = {}, {}

    now = time.time()
    age = now - entry.get("at", 0)
    # Un límite que ya se reinició no vale: su porcentaje es del ciclo pasado.
    old = [limit for limit in entry.get("limits", [])
           if not limit["resetsAt"] or limit["resetsAt"] > now] if age < KEEP else []

    if (old and age < FRESH) or now < entry.get("notBefore", 0):
        return old

    try:
        limits = reader()
        if not limits:
            return old
        entry = {"at": now, "limits": limits}
    except urllib.error.HTTPError as error:
        if error.code != 429:
            return old
        try:
            wait = int(error.headers.get("Retry-After"))
        except (TypeError, ValueError):
            wait = 300
        entry["notBefore"] = now + wait
        limits = old
    except Exception:
        return old

    try:
        # A un archivo aparte y luego se cambia: nadie lo lee a medias.
        with open(CACHE + ".tmp", "w", encoding="utf-8") as f:
            json.dump({**store, cli_id: entry}, f)
        os.replace(CACHE + ".tmp", CACHE)
    except OSError:
        pass
    return limits


def epoch(iso):
    """De "2026-12-23T01:20:00+00:00" a segundos desde 1970; None si no hay."""
    try:
        return int(datetime.fromisoformat(iso).timestamp())
    except (TypeError, ValueError):
        return None


def claude_label(limit):
    """El nombre de un límite, como en /usage pero en español. Se decide por
    `kind`; el modelo de un límite con alcance lo nombra el servidor."""
    kind = limit.get("kind")
    if kind == "session":
        return "Sesión actual"
    if kind == "weekly_all":
        return "Semana · todos los modelos"
    scope = limit.get("scope") or {}
    name = ((scope.get("model") or {}).get("display_name")
            or (scope.get("surface") or {}).get("display_name"))
    if name:
        return ("Semana · " if limit.get("group") == "weekly" else "") + name
    return str(kind or "Límite")


def limits_claude():
    session = session_of(".claude/.credentials.json")["claudeAiOauth"]
    if session.get("expiresAt", 0) / 1000 <= time.time():
        return []

    usage = ask(CLAUDE_USAGE, session["accessToken"], {"anthropic-beta": "oauth-2025-04-20"})
    return [{"label": claude_label(limit),
             "percent": limit["percent"],
             "resetsAt": epoch(limit.get("resets_at"))}
            for limit in usage.get("limits") or []
            if isinstance(limit.get("percent"), (int, float))]


def window_label(seconds):
    """El nombre de un límite de Codex, que solo dice cuánto dura."""
    if seconds == 7 * 86400:
        return "Límite semanal"
    if seconds and seconds % 86400 == 0:
        days = seconds // 86400
        return "Límite diario" if days == 1 else f"Límite de {days} días"
    if seconds:
        return f"Límite de {round(seconds / 3600)} horas"
    return "Límite"


def limits_codex():
    tokens = session_of(".codex/auth.json").get("tokens") or {}
    if not tokens.get("access_token"):
        return []  # con clave de API: se paga por uso, sin límites de plan

    account = tokens.get("account_id")
    usage = ask(CODEX_USAGE, tokens["access_token"],
                {"ChatGPT-Account-Id": account} if account else None)

    # Los del plan, y aparte los de algún modelo con límite propio.
    groups = [("", usage.get("rate_limit"))]
    groups += [(extra.get("limit_name") or "", extra.get("rate_limit"))
               for extra in usage.get("additional_rate_limits") or []]
    out = []
    for name, group in groups:
        for key in ("primary_window", "secondary_window"):
            window = (group or {}).get(key)
            if window and isinstance(window.get("used_percent"), (int, float)):
                label = window_label(window.get("limit_window_seconds"))
                out.append({"label": f"{name} · {label}" if name else label,
                            "percent": window["used_percent"],
                            "resetsAt": window.get("reset_at") or None})
    return out


def limits_gemini():
    session = session_of(".gemini/oauth_creds.json")
    if session.get("expiry_date", 0) / 1000 <= time.time():
        return []
    token = session["access_token"]

    about = ask(GEMINI_API + "loadCodeAssist", token, body={"metadata": {
        "ideType": "IDE_UNSPECIFIED", "platform": "PLATFORM_UNSPECIFIED", "pluginType": "GEMINI"}})
    project = about.get("cloudaicompanionProject")
    if not project:
        return []
    quota = ask(GEMINI_API + "retrieveUserQuota", token, body={"project": project})

    # Viene uno por modelo y versión. Se juntan por familia, con el más
    # gastado de cada una. Dan lo que QUEDA (0-1): se voltea a lo usado.
    families = {}
    for bucket in quota.get("buckets") or []:
        model, left = bucket.get("modelId") or "", bucket.get("remainingFraction")
        if not model or not isinstance(left, (int, float)):
            continue
        name = ("Flash Lite" if "flash-lite" in model else "Flash" if "flash" in model
                else "Pro" if "pro" in model else model)
        limit = {"label": "Modelos " + name if name != model else model,
                 "percent": round((1 - left) * 100, 1),
                 "resetsAt": epoch(bucket.get("resetTime"))}
        if name not in families or limit["percent"] > families[name]["percent"]:
            families[name] = limit
    return list(families.values())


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
            limits = cached(cli_id, reader)
        except Exception:  # un lector roto no tumba a los demás
            limits = []
        out.append({"id": cli_id, "name": name, "mark": mark, "limits": limits})
    return out


def main():
    clis = demo() if "--demo" in sys.argv[1:] else real()
    print(json.dumps({"clis": clis}), flush=True)


if __name__ == "__main__":
    main()
