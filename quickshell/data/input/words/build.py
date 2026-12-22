#!/usr/bin/env python3
"""Arma words/es-en.txt: qué tan común es cada palabra, en español y en inglés.

No lo corre la shell: el resultado ya va en el repo. Solo hace falta para
rehacerlo (pip install wordfreq). Los datos son de wordfreq, de Robyn Speer
(https://github.com/rspeer/wordfreq), con licencia CC BY-SA 4.0; la lista que
sale de aquí se comparte con la misma.

Cada renglón: palabra, y su frecuencia ×10 en la escala Zipf en español y en
inglés (62 = de las más usadas, 28 = poco usada, 0 = no aparece). Va en orden
alfabético por bytes, para buscar por prefijo sin leerla entera.
"""

import re
from pathlib import Path

from wordfreq import top_n_list, zipf_frequency

FLOOR = 2.8     # lo menos común que entra
SHAPE = re.compile(r"[a-záéíóúüñ]+('[a-z]+)?")

words = {w for lang in ("es", "en") for w in top_n_list(lang, 60000)
         if zipf_frequency(w, lang) >= FLOOR and SHAPE.fullmatch(w) and 2 <= len(w) <= 24}

rows = [f"{w} {round(zipf_frequency(w, 'es') * 10)} {round(zipf_frequency(w, 'en') * 10)}"
        for w in sorted(words, key=lambda w: w.encode())]
out = Path(__file__).with_name("es-en.txt")
out.write_text("# Frecuencias de wordfreq (Robyn Speer), CC BY-SA 4.0. Lo hace build.py.\n"
               + "\n".join(rows) + "\n")
print(len(rows), "palabras")
