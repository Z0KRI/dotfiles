#!/usr/bin/env python3
"""La letra sincronizada de una canción, desde LRCLIB (lrclib.net).

Uso:  lyrics.py "Artista" "Canción" "Disco" SEGUNDOS [--debug]

Escribe en la salida un JSON:

  {"lines": [[12.3, "primera línea"], [15.8, "segunda"], ...]}

con el segundo en que empieza cada línea, o {"lines": []} si no hay letra
sincronizada (o la canción es instrumental). Lo usa
data/media/LyricsRepository.qml.

LRCLIB es gratis, abierta y no pide cuenta. Su letra viene en formato LRC:
una línea por verso con su tiempo delante,

  [01:23.45] I'm begging for you to take my hand

y las líneas vacías son los silencios (la isla los enseña como "• • •").

Cómo la busca:
  1. /api/get con artista, canción, disco y duración: la coincidencia
     exacta (LRCLIB acepta ±2 s de diferencia en la duración).
  2. Si no, /api/search con artista y canción, y se queda con la primera
     sincronizada que dure casi lo mismo (±3 s). Antes de buscar se le
     quitan a la canción los apellidos de Spotify ("- Remastered 2011").

Todo queda en ~/.cache/dotfiles/lyrics, una por canción. Las que no tienen
letra se guardan vacías y vencen a los 7 días (alguien puede subirla).
"""

import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
UA = "dotfiles-shell (https://github.com/Z0KRI/dotfiles)"
EMPTY_DAYS = 7

DEBUG = "--debug" in sys.argv


def log(*parts):
    if DEBUG:
        print("lyrics:", *parts, file=sys.stderr)


def cache_dir():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.environ["HOME"], ".cache")
    path = os.path.join(base, "dotfiles", "lyrics")
    os.makedirs(path, exist_ok=True)
    return path


def get(path, params):
    url = "%s/%s?%s" % (API, path, urllib.parse.urlencode(params))
    log("GET", url)
    request = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(request, timeout=10) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise


def clean_title(title):
    """"Wish You Were Here - Remastered 2011" → "Wish You Were Here"."""
    title = re.sub(r"\s+-\s+.*(remaster|version|live|mono|stereo|edit|mix).*$", "", title, flags=re.I)
    title = re.sub(r"\s*\((feat|with)\.?[^)]*\)", "", title, flags=re.I)
    return title.strip()


def parse_lrc(text):
    lines = []
    for raw in text.splitlines():
        stamps = re.findall(r"\[(\d+):(\d+(?:\.\d+)?)\]", raw)
        if not stamps:
            continue
        words = re.sub(r"\[[^\]]*\]", "", raw).strip()
        for minutes, seconds in stamps:
            lines.append([round(int(minutes) * 60 + float(seconds), 2), words])
    lines.sort(key=lambda line: line[0])
    # Sin silencios al principio (antes del primer verso no hay nada que
    # esperar) ni dos silencios seguidos.
    tidy = []
    for line in lines:
        if line[1] == "" and (not tidy or tidy[-1][1] == ""):
            continue
        tidy.append(line)
    while tidy and tidy[-1][1] == "":
        tidy.pop()
    return tidy


def find(artist, title, album, duration):
    found = get("get", {
        "artist_name": artist,
        "track_name": title,
        "album_name": album,
        "duration": int(round(duration)),
    }) if duration > 0 else None
    if found and found.get("syncedLyrics"):
        return found["syncedLyrics"]
    if found and found.get("instrumental"):
        return ""

    results = get("search", {"artist_name": artist, "track_name": clean_title(title)}) or []
    for item in results:
        synced = item.get("syncedLyrics")
        if not synced:
            continue
        if duration > 0 and abs(float(item.get("duration") or 0) - duration) > 3:
            continue
        return synced
    return ""


def main():
    args = [a for a in sys.argv[1:] if a != "--debug"]
    if len(args) < 4:
        return 2
    artist, title, album = args[0], args[1], args[2]
    try:
        duration = float(args[3])
    except ValueError:
        duration = 0.0
    if not artist or not title:
        print(json.dumps({"lines": []}))
        return 0

    key = hashlib.sha1(("%s|%s|%s|%d" % (artist, title, album, round(duration))).lower().encode()).hexdigest()
    path = os.path.join(cache_dir(), key + ".json")
    if os.path.exists(path):
        with open(path) as cached:
            data = json.load(cached)
        fresh = time.time() - os.path.getmtime(path) < EMPTY_DAYS * 86400
        if data.get("lines") or fresh:
            log("de la caché")
            print(json.dumps(data))
            return 0

    data = {"lines": parse_lrc(find(artist, title, album, duration))}
    with open(path, "w") as out:
        json.dump(data, out, ensure_ascii=False)
    log(len(data["lines"]), "líneas")
    print(json.dumps(data, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        log("falló:", repr(error))
        sys.exit(1)
