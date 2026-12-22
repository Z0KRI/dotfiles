/* Autocorrección: la parte de lenguaje. Ver la cabecera de autocorrect.c. */
#ifndef AUTOCORRECT_H
#define AUTOCORRECT_H

#include <stdbool.h>
#include <stddef.h>

/* Carga la lista de frecuencias y los diccionarios de hunspell. Falso si no
 * hay ninguno de los dos idiomas: sin diccionario no se corrige. */
bool ac_init(const char *words_path);

/* Una palabra que no se vuelve a corregir (en cualquier combinación de
 * mayúsculas). ac_forget las olvida todas. */
void ac_learn(const char *word);
void ac_forget(void);

/* La corrección de `word`, o falso si está bien o no hay una clara.
 * `context` es lo escrito antes (para saber en qué idioma vas) y
 * `sentence_start`, si la palabra empieza oración. */
bool ac_correct(const char *word, const char *context, bool sentence_start,
                char *out, size_t size);

/* ¿Puede ser el principio de una palabra común? ("gustar" de "gustaría"). */
bool ac_is_prefix(const char *word);

/* Las letras de una palabra; lo usa también quien la recorta del texto. */
bool ac_is_letter(unsigned cp);

/* Lee un carácter UTF-8 y avanza; 0 al final. */
unsigned ac_next(const char **s);

#endif
