#!/usr/bin/env python3
"""La carátula en movimiento (Album Motion) de un disco, desde Apple Music.

Uso:  motion-art.py "Artista" "Disco" [--debug]

Escribe en la salida la ruta de un .mp4 chico, sin audio, listo para
repetirse en bucle; o nada si el disco no tiene (la isla deja entonces la
carátula fija). Lo usa data/media/MotionArtRepository.qml.

Cómo lo encuentra (no es una API pública: es lo mismo que hace la página
de music.apple.com en el navegador):

  1. Un permiso ("token") de la página web de Apple Music. Viene dentro de
     su JavaScript; es el mismo para todo el mundo y dura meses. Se guarda
     en la caché y solo se vuelve a sacar cuando deja de servir.
  2. Busca el disco en el catálogo con ese permiso y se queda con los del
     mismo artista que se llaman EXACTAMENTE igual. Solo si no hay ninguno
     acepta los que cambian en lo de los paréntesis ("evermore" por
     "evermore (deluxe version)"). Uno que solo empieza igual no cuenta:
     mejor la carátula del reproductor que el video de otro disco.
  3. Pide el disco con su "editorialVideo": ahí viene, si existe, el video
     cuadrado (motionDetailSquare). Es una lista de reproducción .m3u8 con
     varias calidades.
  4. Escoge la calidad H.264 más chica que todavía se ve bien (≥ 480 px) y
     ffmpeg la convierte a un mp4 de 480 px. La isla la enseña a 136.

Todo queda en ~/.cache/dotfiles/motion-art: el video por disco, y una marca
".none" para los que no tienen, así no se pregunta en cada canción. La
marca vence a los 30 días, por si Apple le agrega video después.

Si algo falla (sin internet, Apple cambió la página, falta ffmpeg) no
escribe nada y sale con un código distinto de 0: la isla sigue con la
carátula fija. Con --debug cuenta en stderr qué pasó.
"""

import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request

STOREFRONT = "us"
TARGET = 480          # ancho final del video, en px
NONE_DAYS = 30        # cuánto vale la marca de "no tiene"
UA = ("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0 Safari/537.36")

DEBUG = "--debug" in sys.argv


def log(*parts):
    if DEBUG:
        print("motion-art:", *parts, file=sys.stderr)


def cache_dir():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.environ["HOME"], ".cache")
    path = os.path.join(base, "dotfiles", "motion-art")
    os.makedirs(path, exist_ok=True)
    return path


def fetch(url, headers=None, timeout=15):
    request = urllib.request.Request(url, headers={"User-Agent": UA, **(headers or {})})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read().decode("utf-8", "replace")


# ── 1. el permiso ─────────────────────────────────────────────────

def jwt_kid(token):
    try:
        head = token.split(".")[0]
        head += "=" * (-len(head) % 4)
        return json.loads(base64.urlsafe_b64decode(head)).get("kid", "")
    except Exception:
        return ""


# Cualquier JWT: "eyJ" es '{"' en base64. No se fija la letra siguiente
# porque depende del orden de las claves del encabezado, y Apple lo cambió
# ({"typ":… da "eyJ0", {"alg":… daba "eyJh"). Quién es el bueno lo decide
# jwt_kid(), no el patrón.
JWT = re.compile(r"eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}")


def find_token(text):
    """El permiso de la web: un JWT cuyo encabezado dice kid "WebPlayKid"."""
    for token in JWT.findall(urllib.parse.unquote(text)):
        if jwt_kid(token) == "WebPlayKid":
            return token
    return ""


def scrape_token():
    """El permiso vive en el JavaScript de music.apple.com, pero no siempre en
    el archivo principal: la página está partida en pedazos ("chunks") que el
    principal importa. Se busca en la página, en el principal y luego en los
    pedazos que nombra, hasta encontrarlo."""
    base = "https://music.apple.com"
    page = fetch("%s/%s/browse" % (base, STOREFRONT))
    token = find_token(page)
    if token:
        return token

    queue = re.findall(r'src="(/assets/[^"]+\.js)"', page)
    seen = set()
    log("scripts:", queue)
    while queue and len(seen) < 80:
        script = queue.pop(0)
        if script in seen:
            continue
        seen.add(script)
        try:
            code = fetch(base + script)
        except Exception as error:
            log("no pude leer", script, error)
            continue
        token = find_token(code)
        if token:
            log("permiso en", script, "(revisé %d archivos)" % len(seen))
            return token
        # Los pedazos que importa: "./foo~abc.js" o "/assets/foo~abc.js".
        for name in re.findall(r'["\'`](?:\./|/assets/)([\w.~-]+\.js)["\'`]', code):
            path = "/assets/" + name
            if path not in seen:
                queue.append(path)
    raise RuntimeError("no encontré el permiso en la página de Apple Music (revisé %d archivos)" % len(seen))


def api(path, token, params=None):
    url = "https://amp-api.music.apple.com/v1/catalog/%s/%s" % (STOREFRONT, path)
    if params:
        url += "?" + urllib.parse.urlencode(params)
    return json.loads(fetch(url, {
        "Authorization": "Bearer " + token,
        "Origin": "https://music.apple.com",
    }))


def token_for(cache):
    path = os.path.join(cache, "token")
    if os.path.exists(path):
        token = open(path).read().strip()
        try:
            api("search", token, {"term": "a", "types": "albums", "limit": 1})
            return token
        except Exception as error:
            log("el permiso guardado ya no sirve:", error)
    token = scrape_token()
    with open(path, "w") as out:
        out.write(token)
    return token


# ── 2. el disco ───────────────────────────────────────────────────

def norm(text):
    """"evermore (deluxe version)" → "evermore"; "Wreck - Single" → "wreck"."""
    text = text.lower()
    text = re.sub(r"[\(\[][^\)\]]*[\)\]]", " ", text)
    text = re.sub(r"\s+-\s+(single|ep)\s*$", " ", text)
    text = re.sub(r"[^\w]+", " ", text)
    return text.strip()


def first_artist(text):
    return re.split(r",|&| feat\.? | ft\.? | x ", text.lower())[0].strip()


def candidates(artist, album, token):
    found = api("search", token, {
        "term": "%s %s" % (first_artist(artist), norm(album)),
        "types": "albums",
        "limit": 15,
    })
    albums = found.get("results", {}).get("albums", {}).get("data", [])
    want_album = norm(album)
    want_artist = norm(first_artist(artist))

    # Si hay uno que se llama EXACTAMENTE igual, solo ese: "1989 (Taylor's
    # Version)" y "1989" son discos distintos, con otra portada y otro video,
    # aunque sin paréntesis se lean igual. Solo si no hay ninguno se acepta la
    # misma familia ("evermore" para "evermore (deluxe version)", cuando Apple
    # no tiene la deluxe). Los que solo empiezan igual ("OK Computer
    # OKNOTOK" para "OK Computer") no cuentan: sin video, la isla enseña la
    # carátula del reproductor, que siempre es la correcta.
    same, family = [], []
    for item in albums:
        attrs = item.get("attributes", {})
        raw = attrs.get("name", "").strip().lower()
        who = norm(attrs.get("artistName", ""))
        if not want_artist or (want_artist not in who and who not in want_artist):
            continue
        if raw == album.strip().lower():
            same.append(item["id"])
        elif norm(raw) == want_album:
            family.append(item["id"])
    log("candidatos:", same or family, "(nombre exacto)" if same else "(misma familia)")
    return (same or family)[:4]


# ── 3. el video ───────────────────────────────────────────────────

def square_m3u8(album_id, token):
    data = api("albums/" + album_id, token, {"extend": "editorialVideo"})
    video = data["data"][0].get("attributes", {}).get("editorialVideo", {})
    for key in ("motionDetailSquare", "motionSquareVideo1x1"):
        url = video.get(key, {}).get("video")
        if url:
            return url
    return ""


def pick_variant(master_url):
    """La calidad H.264 más chica con al menos TARGET px; si no hay, la más chica."""
    text = fetch(master_url)
    variants = []
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if not line.startswith("#EXT-X-STREAM-INF"):
            continue
        uri = next((l for l in lines[i + 1:] if l and not l.startswith("#")), "")
        size = re.search(r"RESOLUTION=(\d+)x(\d+)", line)
        width = int(size.group(1)) if size else 0
        avc = "avc1" in line
        variants.append((width, avc, urllib.parse.urljoin(master_url, uri)))
    if not variants:
        return master_url   # ya era una sola calidad

    good = sorted(v for v in variants if v[1] and v[0] >= TARGET)
    if good:
        return good[0][2]
    any_avc = sorted(v for v in variants if v[1])
    return (any_avc or sorted(variants))[0][2]


def convert(source, target):
    partial = target + ".part.mp4"
    subprocess.run([
        "ffmpeg", "-nostdin", "-y", "-loglevel", "error",
        "-i", source,
        "-an",
        "-vf", "scale=%d:-2" % TARGET,
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "24",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart",
        partial,
    ], check=True, timeout=180)
    os.replace(partial, target)


# ── todo junto ────────────────────────────────────────────────────

def main():
    args = [a for a in sys.argv[1:] if a != "--debug"]
    if len(args) < 2 or not args[1].strip():
        return 2
    artist, album = args[0], args[1]

    cache = cache_dir()
    # Con el nombre completo del disco, no con norm(): "1989" y "1989
    # (Taylor's Version)" son discos distintos y no deben compartir video
    # ni marca de "no tiene".
    key = hashlib.sha1(("%s|%s" % (norm(first_artist(artist)), album.strip().lower())).encode()).hexdigest()
    video = os.path.join(cache, key + ".mp4")
    none = os.path.join(cache, key + ".none")

    if os.path.exists(video):
        print(video)
        return 0
    if os.path.exists(none) and time.time() - os.path.getmtime(none) < NONE_DAYS * 86400:
        log("ya se sabe que no tiene")
        return 0
    if shutil.which("ffmpeg") is None:
        log("falta ffmpeg")
        return 3

    token = token_for(cache)
    for album_id in candidates(artist, album, token):
        m3u8 = square_m3u8(album_id, token)
        log(album_id, "→", m3u8 or "sin video")
        if m3u8:
            convert(pick_variant(m3u8), video)
            print(video)
            return 0

    open(none, "w").close()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        log("falló:", repr(error))
        sys.exit(1)
