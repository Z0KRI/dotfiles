/*
 * autocorrect: decide si una palabra está mal escrita y cuál es la buena.
 *
 * Es la parte de lenguaje de caps-caret.c (que ve lo que escribes, enseña la
 * burbuja y cambia la palabra). Aquí no hay Wayland: entra una palabra y sale
 * su corrección, así que se puede probar sola (abajo, AUTOCORRECT_TEST).
 *
 * Usa dos fuentes, porque ninguna basta:
 *
 *   - hunspell (los diccionarios de LibreOffice) sabe qué palabras EXISTEN,
 *     con todas sus conjugaciones, pero no cuáles se usan: para «qeu» le da
 *     igual «que» que «queo».
 *   - words/es-en.txt sabe cuáles se usan y cuánto, pero no las tiene todas.
 *
 * Escribes en español con palabras en inglés: si la palabra existe en
 * cualquiera de los dos, está bien y no se toca.
 *
 * Las reglas:
 *   1. No se tocan: las de menos de 3 letras, las que llevan números o
 *      mayúsculas en medio (iPhone, camelCase, SIGLAS), los nombres propios
 *      (mayúscula a media oración) ni las aprendidas.
 *   2. Cada candidata cuesta según el error: un acento casi nada, una letra
 *      repetida, volteada o de la tecla de al lado poco, otra letra más.
 *   3. Gana la que mejor equilibra lo común que es y lo poco que cuesta. Si
 *      dos quedan casi empatadas, o la mejor queda lejos, no se corrige:
 *      cambiar una palabra buena molesta más que dejar una mala.
 */

#include "autocorrect.h"

#include <iconv.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <hunspell/hunspell.h>

#define MAX_LEN 24      /* letras por palabra */

/* ── Letras ── */

unsigned ac_next(const char **s)
{
    const unsigned char *p = (const unsigned char *)*s;
    if (!*p)
        return 0;
    int extra = *p < 0x80 ? 0 : *p < 0xe0 ? 1 : *p < 0xf0 ? 2 : 3;
    unsigned cp = extra == 0 ? *p : *p & (0x3f >> extra);
    p++;
    while (extra-- > 0 && (*p & 0xc0) == 0x80)
        cp = cp << 6 | (*p++ & 0x3f);
    *s = (const char *)p;
    return cp;
}

static bool is_upper(unsigned c)
{
    return (c >= 'A' && c <= 'Z') || (c >= 0xc0 && c <= 0xde && c != 0xd7);
}

static unsigned lower(unsigned c) { return is_upper(c) ? c + 32 : c; }
static unsigned upper(unsigned c)
{
    return (c >= 'a' && c <= 'z') || (c >= 0xe0 && c <= 0xfe && c != 0xf7) ? c - 32 : c;
}

bool ac_is_letter(unsigned c)
{
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
        || (c >= 0xc0 && c <= 0x24f && c != 0xd7 && c != 0xf7);
}

/* La letra sin acento ni diéresis. */
static unsigned base(unsigned c)
{
    switch (c) {
    case 0xe1: return 'a';
    case 0xe9: return 'e';
    case 0xed: return 'i';
    case 0xf3: return 'o';
    case 0xfa: case 0xfc: return 'u';
    case 0xf1: return 'n';
    default: return c;
    }
}

struct word {
    uint16_t c[MAX_LEN + 3];    /* todas las letras de aquí caben en 16 bits */
    int n;
};

static bool decode(const char *s, struct word *w)
{
    w->n = 0;
    unsigned c;
    while ((c = ac_next(&s))) {
        if (w->n >= MAX_LEN || c > 0xffff)
            return false;
        w->c[w->n++] = c == 0x2019 ? '\'' : c;
    }
    return true;
}

static void encode(const struct word *w, char *out, size_t size)
{
    size_t at = 0;
    for (int i = 0; i < w->n && at + 3 < size; i++) {
        const uint32_t c = w->c[i];
        if (c < 0x80) {
            out[at++] = c;
        } else {
            out[at++] = 0xc0 | c >> 6;
            out[at++] = 0x80 | (c & 0x3f);
        }
    }
    out[at] = 0;
}

/* Un bit por letra (sin acento): para descartar palabras que no se parecen
 * sin compararlas letra por letra. */
static uint32_t letters_of(const struct word *w)
{
    uint32_t bits = 0;
    for (int i = 0; i < w->n; i++) {
        const uint32_t b = base(w->c[i]);
        if (b >= 'a' && b <= 'z')
            bits |= 1u << (b - 'a');
    }
    return bits;
}

/* ── La lista de frecuencias ── */

enum lang { ES, EN };

struct entry {
    char *text;
    struct word w;
    uint32_t letters;
    float zipf[2];
};

static struct entry *list;
static int list_n;

static bool load_words(const char *path)
{
    FILE *f = fopen(path, "r");
    if (!f)
        return false;
    int room = 0;
    char line[160], text[100];
    while (fgets(line, sizeof line, f)) {
        int es, en;
        if (line[0] == '#' || sscanf(line, "%99s %d %d", text, &es, &en) != 3)
            continue;
        if (list_n == room) {
            room = room ? room * 2 : 32768;
            struct entry *grown = realloc(list, room * sizeof *list);
            if (!grown)
                break;
            list = grown;
        }
        struct entry *e = &list[list_n];
        if (!decode(text, &e->w) || !(e->text = strdup(text)))
            continue;
        e->letters = letters_of(&e->w);
        e->zipf[ES] = es / 10.0f;
        e->zipf[EN] = en / 10.0f;
        list_n++;
    }
    fclose(f);
    return list_n > 0;
}

/* La primera entrada que no va antes de `text`. */
static int lower_bound(const char *text)
{
    int lo = 0, hi = list_n;
    while (lo < hi) {
        const int mid = (lo + hi) / 2;
        if (strcmp(list[mid].text, text) < 0)
            lo = mid + 1;
        else
            hi = mid;
    }
    return lo;
}

static const struct entry *find(const char *text)
{
    const int i = lower_bound(text);
    return i < list_n && !strcmp(list[i].text, text) ? &list[i] : NULL;
}

/* ── hunspell ── */

static struct {
    Hunhandle *h;
    iconv_t to;     /* de UTF-8 a como venga el diccionario */
} dict[2];

static void open_dict(enum lang lang, const char *const *names)
{
    for (; *names; names++) {
        char aff[128], dic[128];
        snprintf(aff, sizeof aff, "/usr/share/hunspell/%s.aff", *names);
        snprintf(dic, sizeof dic, "/usr/share/hunspell/%s.dic", *names);
        if (access(aff, R_OK) || access(dic, R_OK))
            continue;
        Hunhandle *h = Hunspell_create(aff, dic);
        if (!h)
            continue;
        const iconv_t to = iconv_open(Hunspell_get_dic_encoding(h), "UTF-8");
        if (to == (iconv_t)-1) {
            Hunspell_destroy(h);
            continue;
        }
        dict[lang].h = h;
        dict[lang].to = to;
        return;
    }
}

static bool exists(enum lang lang, const char *text)
{
    if (!dict[lang].h)
        return false;
    char in[128], out[128], *from = in, *to = out;
    snprintf(in, sizeof in, "%s", text);
    size_t in_left = strlen(in), out_left = sizeof out - 1;
    iconv(dict[lang].to, NULL, NULL, NULL, NULL);
    if (iconv(dict[lang].to, &from, &in_left, &to, &out_left) == (size_t)-1)
        return false;   /* una letra que ese idioma ni tiene */
    *to = 0;
    return Hunspell_spell(dict[lang].h, out) != 0;
}

/* ── Las aprendidas ── */

static char (*learned)[MAX_LEN * 2 + 1];
static int learned_n, extra_n;      /* las primeras `extra_n` son de extra.txt */

static bool to_key(const char *word, char *key, size_t size)
{
    struct word w;
    if (!decode(word, &w))
        return false;
    for (int i = 0; i < w.n; i++)
        w.c[i] = lower(w.c[i]);
    encode(&w, key, size);
    return true;
}

static bool is_learned(const char *key)
{
    for (int i = 0; i < learned_n; i++)
        if (!strcmp(learned[i], key))
            return true;
    return false;
}

void ac_learn(const char *word)
{
    char key[MAX_LEN * 2 + 1];
    if (!to_key(word, key, sizeof key) || !key[0] || is_learned(key))
        return;
    void *grown = realloc(learned, (learned_n + 1) * sizeof *learned);
    if (!grown)
        return;
    learned = grown;
    strcpy(learned[learned_n++], key);
}

void ac_forget(void) { learned_n = extra_n; }

/* extra.txt, junto a la lista: se aprenden al arrancar y no se olvidan. */
static void load_extra(const char *words_path)
{
    char path[1024], line[160], text[100];
    const char *slash = strrchr(words_path, '/');
    snprintf(path, sizeof path, "%.*sextra.txt", slash ? (int)(slash - words_path + 1) : 0, words_path);
    FILE *f = fopen(path, "r");
    if (!f)
        return;
    while (fgets(line, sizeof line, f))
        if (line[0] != '#' && sscanf(line, "%99s", text) == 1)
            ac_learn(text);
    fclose(f);
    extra_n = learned_n;
}

bool ac_init(const char *words_path)
{
    static const char *const es[] = { "es_MX", "es_ES", "es_US", "es_ANY", NULL };
    static const char *const en[] = { "en_US", "en_GB", NULL };
    if (!load_words(words_path))
        return false;
    open_dict(ES, es);
    open_dict(EN, en);
    load_extra(words_path);
    /* Solo con el de inglés, todo el español saldría mal. */
    return dict[ES].h != NULL;
}

/* ── Cuánto cuesta un error ── */

static const char *const NEAR[26] = {
    ['a' - 'a'] = "qwsz",  ['b' - 'a'] = "vghn",  ['c' - 'a'] = "xdfv", ['d' - 'a'] = "serfcx",
    ['e' - 'a'] = "wsdr",  ['f' - 'a'] = "drtgvc", ['g' - 'a'] = "ftyhbv", ['h' - 'a'] = "gyujnb",
    ['i' - 'a'] = "ujko",  ['j' - 'a'] = "huikmn", ['k' - 'a'] = "jiolm", ['l' - 'a'] = "kop",
    ['m' - 'a'] = "njk",   ['n' - 'a'] = "bhjm",  ['o' - 'a'] = "iklp", ['p' - 'a'] = "ol",
    ['q' - 'a'] = "wa",    ['r' - 'a'] = "edft",  ['s' - 'a'] = "awedxz", ['t' - 'a'] = "rfgy",
    ['u' - 'a'] = "yhji",  ['v' - 'a'] = "cfgb",  ['w' - 'a'] = "qase", ['x' - 'a'] = "zsdc",
    ['y' - 'a'] = "tghu",  ['z' - 'a'] = "asx",
};

static bool near_key(uint32_t a, uint32_t b)
{
    return a >= 'a' && a <= 'z' && b < 0x80 && strchr(NEAR[a - 'a'], (int)b);
}

/* Las que en español suenan igual (o casi) y se confunden al escribir. */
static bool sounds_like(uint32_t a, uint32_t b)
{
    static const char *const pairs[] = { "bv", "sc", "sz", "cz", "gj", "yl", "qk", "ck", "xj", "mn", NULL };
    for (int i = 0; pairs[i]; i++)
        if ((a == (uint32_t)pairs[i][0] && b == (uint32_t)pairs[i][1])
            || (a == (uint32_t)pairs[i][1] && b == (uint32_t)pairs[i][0]))
            return true;
    return false;
}

static float swap_cost(uint32_t typed, uint32_t want)
{
    if (typed == want)
        return 0;
    const uint32_t a = base(typed), b = base(want);
    if (a == b)
        return 0.25f;       /* solo el acento */
    if (sounds_like(a, b))
        return 0.6f;
    return near_key(a, b) ? 0.8f : 1.3f;
}

/* Distancia de lo escrito (`t`) a la candidata (`w`), con volteos. Se
 * abandona al pasar de `limit`. */
static float distance(const struct word *t, const struct word *w, float limit)
{
    float d[MAX_LEN + 4][MAX_LEN + 4];
    float previous = 0;
    d[0][0] = 0;
    for (int i = 0; i <= t->n; i++) {
        float best = 1e9f;
        for (int j = 0; j <= w->n; j++) {
            if (i == 0 && j == 0) {
                best = 0;
                continue;
            }
            float v = 1e9f;
            if (i > 0) {
                /* Una letra de más: repetida, de la tecla de al lado, u otra. */
                const uint32_t c = t->c[i - 1];
                const uint32_t before = i > 1 ? t->c[i - 2] : 0, after = i < t->n ? t->c[i] : 0;
                const float cost = c == before || c == after ? 0.4f
                    : near_key(c, before) || near_key(c, after) ? 0.75f : 0.9f;
                if (d[i - 1][j] + cost < v)
                    v = d[i - 1][j] + cost;
            }
            if (j > 0) {
                /* Una letra que falta: la doble (ll, rr, cc), la h muda, u otra. */
                const uint32_t c = w->c[j - 1];
                const uint32_t before = j > 1 ? w->c[j - 2] : 0;
                const float cost = c == before ? 0.5f : c == 'h' ? 0.6f : 0.9f;
                if (d[i][j - 1] + cost < v)
                    v = d[i][j - 1] + cost;
            }
            if (i > 0 && j > 0) {
                const float cost = swap_cost(t->c[i - 1], w->c[j - 1]);
                if (d[i - 1][j - 1] + cost < v)
                    v = d[i - 1][j - 1] + cost;
            }
            if (i > 1 && j > 1 && t->c[i - 1] != t->c[i - 2]
                && base(t->c[i - 1]) == base(w->c[j - 2]) && base(t->c[i - 2]) == base(w->c[j - 1])) {
                const float accent = (t->c[i - 1] != w->c[j - 2] || t->c[i - 2] != w->c[j - 1]) ? 0.2f : 0;
                if (d[i - 2][j - 2] + 0.55f + accent < v)
                    v = d[i - 2][j - 2] + 0.55f + accent;
            }
            d[i][j] = v;
            if (v < best)
                best = v;
        }
        /* Un volteo salta un renglón: hay que mirar también el anterior. */
        if (best > limit && previous > limit)
            return 1e9f;
        previous = best;
    }
    float total = d[t->n][w->n];
    /* La primera letra casi nunca es la que falla. */
    if (t->n && w->n && base(t->c[0]) != base(w->c[0]) && !(t->n > 1 && w->n > 1 && t->c[1] == w->c[0]))
        total += w->c[0] == 'h' ? 0 : 0.4f;
    return total;
}

/* Cuánto error se acepta según el largo: en una palabra corta, dos letras
 * cambiadas ya son otra palabra. */
static float allowance(int n)
{
    return n <= 3 ? 0.8f : n == 4 ? 1.0f : n <= 6 ? 1.4f : n <= 8 ? 1.8f : 2.2f;
}

/* ── En qué idioma vas ── */

/* Mira las últimas palabras y cuáles son más de un idioma que del otro:
 * de −1 (español) a 1 (inglés). */
static float language_of(const char *context)
{
    char words[8][64];
    int count = 0, at = 0;
    char now[64];
    for (const char *s = context;;) {
        const char *start = s;
        const unsigned c = ac_next(&s);
        if (c && ac_is_letter(c)) {
            if (at + (s - start) < (long)sizeof now - 1) {
                memcpy(now + at, start, s - start);
                at += s - start;
            }
        } else {
            if (at) {
                now[at] = 0;
                strcpy(words[count++ % 8], now);
                at = 0;
            }
            if (!c)
                break;
        }
    }
    if (count > 8)
        count = 8;
    float sum = 0;
    for (int i = 0; i < count; i++) {
        char key[MAX_LEN * 2 + 1];
        const struct entry *e = to_key(words[i], key, sizeof key) ? find(key) : NULL;
        if (!e)
            continue;
        const float lean = e->zipf[EN] - e->zipf[ES];
        sum += lean > 1 ? 1 : lean < -1 ? -1 : 0;
    }
    return count ? sum / count : 0;
}

/* ── Elegir ── */

struct best {
    struct word w;
    float score, cost, runner;
};

static void consider(struct best *best, const struct word *w, float zipf, float cost)
{
    const float score = zipf - 2.0f * cost;
    if (best->w.n == w->n && !memcmp(best->w.c, w->c, w->n * sizeof *w->c)) {
        if (score > best->score)
            best->score = score;
        return;
    }
    if (score > best->score) {
        best->runner = best->score;
        best->w = *w;
        best->score = score;
        best->cost = cost;
    } else if (score > best->runner) {
        best->runner = score;
    }
}

/* Una candidata que no está en la lista: cuenta si hunspell la conoce
 * (conjugaciones poco usadas). También se prueba con un acento. */
static void try_rare(struct best *best, const struct word *typed, struct word *w)
{
    static const uint32_t accents[5][2] = {
        { 'a', 0xe1 }, { 'e', 0xe9 }, { 'i', 0xed }, { 'o', 0xf3 }, { 'u', 0xfa },
    };
    char text[MAX_LEN * 2 + 8];
    for (int i = -1; i < w->n; i++) {
        uint32_t plain = 0;
        if (i >= 0) {
            for (int a = 0; a < 5; a++)
                if (w->c[i] == accents[a][0])
                    plain = accents[a][0], w->c[i] = accents[a][1];
            if (!plain)
                continue;
        }
        encode(w, text, sizeof text);
        if (exists(ES, text)) {
            const float cost = distance(typed, w, 3);
            if (cost <= allowance(typed->n))
                consider(best, w, 2.0f, cost);
        }
        if (plain)
            w->c[i] = plain;
    }
}

static void search_rare(struct best *best, const struct word *t)
{
    static const char alphabet[] = "abcdefghijklmnopqrstuvwxyz";
    struct word w = *t;
    try_rare(best, t, &w);
    for (int i = 0; i < t->n; i++) {                /* sobra una */
        w.n = t->n - 1;
        memcpy(w.c, t->c, i * sizeof *w.c);
        memcpy(w.c + i, t->c + i + 1, (t->n - i - 1) * sizeof *w.c);
        try_rare(best, t, &w);
    }
    for (int i = 0; i + 1 < t->n; i++) {            /* dos volteadas */
        w = *t;
        w.c[i] = t->c[i + 1];
        w.c[i + 1] = t->c[i];
        try_rare(best, t, &w);
    }
    for (int k = 0; k <= 26; k++) {
        const uint32_t c = k == 26 ? 0xf1 : (uint32_t)alphabet[k];
        for (int i = 0; i < t->n; i++) {            /* una cambiada */
            w = *t;
            w.c[i] = c;
            try_rare(best, t, &w);
        }
        if (t->n < MAX_LEN) {
            for (int i = 0; i <= t->n; i++) {       /* falta una */
                w.n = t->n + 1;
                memcpy(w.c, t->c, i * sizeof *w.c);
                w.c[i] = c;
                memcpy(w.c + i + 1, t->c + i, (t->n - i) * sizeof *w.c);
                try_rare(best, t, &w);
            }
        }
    }
}

/* ¿Solo cambian los acentos? */
static bool only_accents(const struct word *a, const struct word *b)
{
    if (a->n != b->n)
        return false;
    for (int i = 0; i < a->n; i++)
        if (base(a->c[i]) != base(b->c[i]))
            return false;
    return true;
}

bool ac_correct(const char *word, const char *context, bool sentence_start,
                char *out, size_t size)
{
    struct word typed;
    if (!dict[ES].h || !decode(word, &typed) || typed.n < 3)
        return false;

    const bool capital = is_upper(typed.c[0]);
    if (capital && !sentence_start)
        return false;                               /* un nombre */
    for (int i = 0; i < typed.n; i++) {
        if (i && is_upper(typed.c[i]))
            return false;                           /* SIGLAS, iPhone */
        if (!ac_is_letter(typed.c[i]) && typed.c[i] != '\'')
            return false;
    }
    typed.c[0] = lower(typed.c[0]);

    char key[MAX_LEN * 2 + 1];
    encode(&typed, key, sizeof key);
    if (is_learned(key) || exists(ES, key))
        return false;
    if (capital && (exists(ES, word) || exists(EN, word)))
        return false;                               /* María, Monday */

    const float english = language_of(context);
    const struct entry *known = find(key);
    const float used = !known ? 0 : known->zipf[ES] > known->zipf[EN] ? known->zipf[ES] : known->zipf[EN];
    const bool in_english = exists(EN, key);
    /* Existe en inglés: está bien, salvo que vayas en español y solo le falte
     * el acento para ser una más común («reunion»; abajo). */
    const bool doubtful = in_english && english < 0;
    if (in_english && !doubtful)
        return false;

    struct best best = { .score = -1e9f, .runner = -1e9f };
    const float limit = allowance(typed.n);
    const uint32_t letters = letters_of(&typed);
    for (int i = 0; i < list_n; i++) {
        const struct entry *e = &list[i];
        if (abs(e->w.n - typed.n) > 2 || __builtin_popcount(e->letters ^ letters) > 4 || e == known)
            continue;
        const float cost = distance(&typed, &e->w, limit);
        if (cost > limit)
            continue;
        /* La lista también trae errores comunes («tambien»): tiene que existir. */
        const float es = exists(ES, e->text) ? e->zipf[ES] - (english > 0 ? 1.2f * english : 0) : 0;
        const float en = exists(EN, e->text) ? e->zipf[EN] - 1.2f * (0.5f - english) : 0;
        const float zipf = es > en ? es : en;
        if (zipf > 0)
            consider(&best, &e->w, zipf, cost);
    }
    if (best.score < 1.5f && !doubtful)
        search_rare(&best, &typed);

    if (best.score < (typed.n >= 6 ? 0.9f : 1.5f) || best.score - best.runner < 0.3f)
        return false;

    const bool accents = only_accents(&typed, &best.w);
    if (doubtful && (!accents || best.score < used))
        return false;
    /* Se usa aunque no esté en el diccionario (jaja, wey, whatsapp): es a
     * propósito, salvo que haya una mucho más común muy cerca («qeu»), o que
     * solo le falte el acento («asi», «tambien»). */
    if (used > 0 && !accents && best.score < used + 1.5f)
        return false;
    /* Y si ya le pusiste un acento y se usa, es un nombre (Berlín, Canadá). */
    if (used >= 3 && strlen(key) > (size_t)typed.n)
        return false;

    if (capital)
        best.w.c[0] = upper(best.w.c[0]);
    encode(&best.w, out, size);
    return true;
}

bool ac_is_prefix(const char *word)
{
    char key[MAX_LEN * 2 + 1];
    if (!to_key(word, key, sizeof key))
        return false;
    const size_t n = strlen(key);
    for (int i = lower_bound(key); i < list_n && !strncmp(list[i].text, key, n); i++)
        if (list[i].text[n] && (list[i].zipf[ES] >= 3.5f || list[i].zipf[EN] >= 4.0f))
            return true;
    return false;
}

#ifdef AUTOCORRECT_TEST
/* cc -DAUTOCORRECT_TEST autocorrect.c -lhunspell-1.7 -o t
 * ./t words/es-en.txt < frases    marca cada palabra que cambiaría */
int main(int argc, char **argv)
{
    char line[4096];
    if (argc < 2 || !ac_init(argv[1]))
        return 1;
    while (fgets(line, sizeof line, stdin)) {
        bool start = true;
        for (const char *s = line; *s;) {
            const char *from = s, *end = s;
            unsigned c;
            while ((c = ac_next(&s)) && (ac_is_letter(c) || c == '\'' || c == 0x2019))
                end = s;
            if (end > from) {
                char word[128] = "", before[4096] = "", fixed[128];
                if (end - from < 127)
                    memcpy(word, from, end - from);
                memcpy(before, line, from - line);
                if (ac_correct(word, before, start, fixed, sizeof fixed))
                    printf("%s[→%s]", word, fixed);
                else
                    printf("%s", word);
                start = false;
            }
            if (!c)
                break;
            printf("%.*s", (int)(s - end), end);
            if (c == '.' || c == '?' || c == '!')
                start = true;
        }
    }
}
#endif
