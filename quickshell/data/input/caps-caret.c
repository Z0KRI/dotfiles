/*
 * caps-caret: lo que sale debajo del cursor de TEXTO: la pastilla ⇪ de Bloq
 * Mayús y la burbuja de la autocorrección.
 *
 * Lo arranca data/input/CapsLockRepository.qml (a través de caps-caret.sh,
 * que lo compila la primera vez) y vive lo que vive la shell. Existe porque
 * en Wayland la shell no tiene cómo saber ninguna de las dos cosas:
 *
 *   - Bloq Mayús: Hyprland no avisa cuando cambia. Se lee la lucecita del
 *     teclado (/sys/class/leds/<teclado>::capslock/brightness), que el compositor
 *     enciende y apaga. La lee cualquiera, sin permisos, y vale para todos
 *     los teclados (el Magic Keyboard por Bluetooth también tiene la suya).
 *
 *   - El cursor de texto (la rayita donde escribes): solo lo saben la app y
 *     el compositor. Las apps se lo dicen a Hyprland por text-input-v3, para
 *     que el MÉTODO DE ENTRADA (fcitx5, ibus…) ponga su ventana de candidatos
 *     justo debajo. Este programa se registra como método de entrada
 *     (input-method-v2) y usa esa misma ventana para la pastilla: Hyprland la
 *     coloca pegada al cursor de texto. Así funciona en GTK3/GTK4, Qt,
 *     Firefox/Zen y en terminales como Ghostty; antes se le preguntaba a cada
 *     app por accesibilidad (AT-SPI), que en GTK4 no avisa al escribir, en
 *     las terminales no contesta y da coordenadas de la ventana, no de la
 *     pantalla.
 *
 * Por eso la pastilla la dibuja este programa y no la shell: un método de
 * entrada solo puede enseñar SU ventana emergente, y Hyprland no le dice en
 * qué parte de la pantalla quedó. Cómo se ve lo manda la shell (Theme.capsLock
 * y el color de acento) por la entrada estándar.
 *
 * La autocorrección vive aquí y no en otro programa porque solo puede haber
 * UN método de entrada a la vez, y corregir es justo su trabajo: la app le
 * cuenta qué hay escrito alrededor del cursor (surrounding_text) y él puede
 * borrar y escribir (delete_surrounding_text, commit_string). Qué está mal y
 * cuál es la buena lo decide autocorrect.c. Cómo va:
 *
 *   - Al escribir una palabra que no existe, sale la burbuja con la buena.
 *   - Con el espacio, se cambia. Con un clic en la burbuja, también.
 *   - Retroceso justo después (3 s) ofrece regresarla a como la escribiste:
 *     sale la burbuja con tu palabra y una flecha. Otro Retroceso, o un clic
 *     en ella, la regresa, y esa no se vuelve a cambiar hasta reiniciar. Si
 *     sigues escribiendo, la corrección se queda (ver `undo`). La × de la
 *     burbuja de una propuesta la aprende para siempre.
 *   - Nada en contraseñas, terminales, correos ni direcciones web (la app
 *     dice qué clase de campo es), ni donde no se sabe dónde está el cursor:
 *     no se cambia nada sin poder enseñártelo.
 *   - El cambio se pide una vez y se comprueba que la app lo hizo bien (sin
 *     pedirlo de nuevo: ver field_changed). Si sale algo que no se explica,
 *     se avisa a la shell (`broken`) y en esa app no se vuelve a tocar nada.
 *
 * Si ya hay otro método de entrada (fcitx5, ibus), Hyprland contesta
 * `unavailable` y este se hace a un lado (no hay pastilla ni corrección).
 * Con la autocorrección apagada se registra SOLO mientras Bloq Mayús está
 * encendido, para no quitarles el lugar. Nunca captura el teclado: lo que
 * escribes le llega a la app igual que sin él. Y lo que escribes no sale de
 * este proceso, salvo la palabra que rechazas.
 *
 * Mensajes de salida (stdout, una línea JSON cada uno)
 * ----------------------------------------------------
 *     {"caps": true}       cambió Bloq Mayús
 *     {"caret": true}      la pastilla está debajo del cursor de texto
 *     {"caret": false}     ya no (Bloq Mayús apagado, o la app no tiene un
 *                          campo de texto activo o no dice dónde está)
 *     {"error": "…"}       algo no deja enseñarla (otro método de entrada)
 *     {"spelling": true}   al arrancar: si hay con qué corregir (hunspell y
 *                          el diccionario de español)
 *     {"learned": "…"}     rechazaste esta corrección: guardarla
 *     {"broken": true}     la app activa no hizo bien el cambio
 *
 * Entrada (stdin, una línea "clave valor" cada una; se aplica al momento)
 * ----------------------------------------------------------------------
 *     width 34   height 24   icon 14   below 6      tamaños, en px lógicos
 *     color #0a84ff          (o #aarrggbb, como lo escribe Qt)
 *     glyph ec77             el código del glifo, en hexadecimal
 *     font SFShellSymbols    la familia de la fuente del glifo
 *     open 260   close 160   overshoot 1.6          la animación
 *     shift 319 175          mover la pastilla esto, en px lógicos (ver
 *                            `shift_x`); "shift 0 0" la devuelve a su sitio
 *     hide 1                 no enseñarla: la dibuja la shell, que en esa app
 *                            sabe mejor dónde está el cursor (Zen, Code);
 *                            "hide 0" la deja salir otra vez
 *     correct 1              la autocorrección, encendida o no
 *     pause 1                en pausa: la app activa es una terminal o un
 *                            editor de código
 *     forget 1               olvidar las aprendidas; luego van una por una
 *     learn zokri            una aprendida
 *     bubble-font Adwaita Sans   bubble-text 14   bubble-height 28
 *     bubble-bg #…   bubble-border #…   bubble-ink #…   bubble-close #…
 *                            cómo se ve la burbuja
 * Si stdin se cierra (la shell se fue), el programa termina.
 *
 * Depuración
 * ----------
 * Con CAPS_CARET_DEBUG=1 en el entorno de la shell, cada aviso de la app
 * (surrounding_text, cause, done…) y cada cambio que se pide quedan, con su
 * hora, en $XDG_RUNTIME_DIR/caps-caret-debug.log (solo lo lees tú). Apagado por
 * defecto, porque ahí queda lo que escribes. Al pasar de 4 MB pasa a
 * caps-caret-debug.log.1 (el anterior se borra): nunca hay más de ~8 MB, y
 * los dos están en la RAM, así que se van al apagar. Sirve para ver qué cuenta cada
 * app y cuándo: así se encontró que Zen cuenta lo que cambia el método de
 * entrada hasta la tecla siguiente.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <limits.h>
#include <math.h>
#include <poll.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/timerfd.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#include <cairo.h>
#include <pango/pangocairo.h>
#include <wayland-client.h>

#include "input-method-unstable-v2-client-protocol.h"

/* Sin hunspell instalado se compila sin autocorrección: Bloq Mayús sigue
 * funcionando (ver caps-caret.sh). */
#ifdef WITH_AUTOCORRECT
#include "autocorrect.h"
#endif

/* De text-input-v3: el método de entrada los recibe tal cual, y para cuatro
 * números no vale la pena traer ese protocolo también. */
enum {
    PURPOSE_NORMAL = 0,
    HINT_HIDDEN_TEXT = 0x40,
    HINT_SENSITIVE_DATA = 0x80,
    CAUSE_OTHER = 1,        /* el texto lo cambió el teclado o la app */
};

/* ── El aspecto (lo manda la shell; estos son los de Theme.capsLock) ── */

static struct {
    double width, height, icon, below, overshoot;
    double r, g, b, a;
    int open_ms, close_ms;
    char glyph[8];      /* en UTF-8 */
    char font[128];
} style = {
    34, 24, 14, 6, 1.6,
    10 / 255.0, 132 / 255.0, 1, 1,
    260, 160,
    "\xee\xb1\xb7",     /* U+EC77, SF "capslock" */
    "SFShellSymbols",
};

struct rgba { double r, g, b, a; };

/* La burbuja de la autocorrección (Theme.autocorrect). */
static struct {
    double height, text;
    struct rgba bg, border, ink, close;
    char font[128];
} bubble = {
    28, 14,
    { 1, 1, 1, 0.98 }, { 0, 0, 0, 0.12 }, { 2 / 255.0, 132 / 255.0, 199 / 255.0, 1 }, { 0, 0, 0, 0.4 },
    "Adwaita Sans",
};

/* Cuánto mover la pastilla dentro de la emergente. Hace falta en los
 * popovers de GTK4 (Renombrar en Archivos): GTK cuenta el cursor desde la
 * esquina del popover y Hyprland lo suma a la de la VENTANA, así que la
 * emergente queda arriba a la izquierda del cursor justo lo que mide esa
 * esquina. La shell la sabe por accesibilidad (caps-focus.py) y la manda;
 * con ella la pastilla vuelve a quedar debajo del cursor. */
static int shift_x, shift_y;

/* La shell la dibuja ella (ver "hide" arriba). */
static bool hidden;

/* ── Wayland ── */

static struct wl_display *display;
static struct wl_compositor *compositor;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct wl_pointer *pointer;
static struct zwp_input_method_manager_v2 *im_manager;

/* El método de entrada: existe solo con Bloq Mayús encendido. */
static struct zwp_input_method_v2 *im;
static struct wl_surface *surface;
static struct zwp_input_popup_surface_v2 *popup;
static struct wl_callback *frame_cb;
static int buffer_scale = 1;

/* El estado que manda el compositor: `activate` y `deactivate` solo
 * cuentan al llegar `done`. */
static bool active_pending, active;
/* Dónde está el cursor de texto, relativo a la ventana emergente. Sin
 * alto, la app todavía no lo ha dicho. */
static int rect_x, rect_y, rect_w, rect_h;

/* ¿El rectángulo es de verdad un cursor de texto? Es una rayita: alto como
 * una línea y casi sin ancho. Cuando la app todavía no ha dicho dónde está su
 * cursor, Hyprland se inventa un cuadro de 500×500; con eso la pastilla salía
 * junto a la ventana. Un cursor nunca mide eso, ni con el texto muy grande:
 * más de CARET_MAX px se trata como "no se sabe dónde está". (Chromium era el
 * caso de siempre: ver ack.) */
#define CARET_MAX 200
static bool caret_known(void)
{
    return rect_h > 0 && rect_h <= CARET_MAX && rect_w <= CARET_MAX;
}

static bool caps;
static bool blocked;    /* otro método de entrada tiene el lugar */

/* La autocorrección: si hay diccionario, y si la shell la quiere. */
static bool spelling, correcting, paused;

/* Lo que ofrece la burbuja ("" = nada que ofrecer) y lo que se ve en ella:
 * al cerrarse se sigue viendo la última palabra. */
static char offer[128], shown_offer[128];
/* La burbuja no ofrece una corrección sino deshacer la que se acaba de hacer:
 * lo que dice es TU palabra (ver `undo`). */
static bool offer_undo, shown_undo;

/* Qué se ve bajo el cursor. */
enum content { NOTHING, PILL, BUBBLE };
static enum content content = NOTHING;

/* Mientras haga falta, este es el método de entrada del sistema. */
static bool want_im(void) { return caps || (spelling && correcting); }

/* ── La animación: abrir (crece con rebote) y cerrar ── */

enum phase { HIDDEN, OPENING, OPEN, CLOSING };
static enum phase phase = HIDDEN;
static double phase_start;      /* ms */
static bool said_caret;         /* lo último que se le dijo a la shell */

static double now_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
}

static void emit(const char *json)
{
    if (printf("%s\n", json) < 0 || fflush(stdout) != 0)
        exit(0);    /* la shell se cerró */
}

/* Ver "Depuración" arriba. */
static FILE *debug_log;
#define DEBUG_MAX (4 << 20)
static void debug_open(void)
{
    const char *on = getenv("CAPS_CARET_DEBUG"), *dir = getenv("XDG_RUNTIME_DIR");
    if (!on || strcmp(on, "1") || !dir)
        return;
    char path[512];
    snprintf(path, sizeof path, "%s/caps-caret-debug.log", dir);
    const int fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0600);
    if (fd >= 0)
        debug_log = fdopen(fd, "a");
}
__attribute__((format(printf, 1, 2)))
static void debug(const char *format, ...)
{
    if (!debug_log)
        return;
    struct timespec ts;
    clock_gettime(CLOCK_REALTIME, &ts);
    struct tm tm;
    localtime_r(&ts.tv_sec, &tm);
    fprintf(debug_log, "%02d:%02d:%02d.%03ld ", tm.tm_hour, tm.tm_min, tm.tm_sec, ts.tv_nsec / 1000000);
    va_list args;
    va_start(args, format);
    vfprintf(debug_log, format, args);
    va_end(args);
    fputc('\n', debug_log);
    fflush(debug_log);

    /* Encendida siempre, crecería sin parar con todo lo que escribes. */
    if (ftell(debug_log) > DEBUG_MAX) {
        const char *dir = getenv("XDG_RUNTIME_DIR");
        char path[512], old[520];
        snprintf(path, sizeof path, "%s/caps-caret-debug.log", dir);
        snprintf(old, sizeof old, "%s.1", path);
        fclose(debug_log);
        debug_log = NULL;
        rename(path, old);
        debug_open();
    }
}

static void say_caret(bool on)
{
    if (on == said_caret)
        return;
    said_caret = on;
    emit(on ? "{\"caret\": true}" : "{\"caret\": false}");
}

/* Las curvas de Qt que usa CapsIndicator.qml: OutBack al abrir, InCubic
 * al cerrar. */
static double out_back(double t, double s)
{
    t -= 1;
    return t * t * ((s + 1) * t + s) + 1;
}

/* ── Dibujar ── */

/* Lugar de sobra para el rebote (la pastilla pasa un poco de su tamaño). */
static const double ROOM = 1.2;

/* Aire alrededor de la burbuja para su sombra. */
static const double SHADOW = 10;

static double box_w, box_h;     /* lo que mide la pastilla o la burbuja */
static double close_w;          /* de eso, lo que ocupa la × */
static double box_x, box_y;     /* dónde quedó, para saber dónde haces clic */

static int logical_w(void)
{
    return (int)ceil(content == BUBBLE ? box_w * 1.1 + SHADOW * 2 : box_w * ROOM) + 2 + shift_x;
}
static int logical_h(void)
{
    return (int)ceil(style.below + (content == BUBBLE ? box_h * 1.1 + SHADOW : box_h * ROOM)) + 2 + shift_y;
}

static PangoLayout *text_layout(cairo_t *cr, const char *family, double size, const char *text)
{
    PangoLayout *layout = pango_cairo_create_layout(cr);
    PangoFontDescription *font = pango_font_description_new();
    pango_font_description_set_family(font, family);
    pango_font_description_set_absolute_size(font, size * PANGO_SCALE);
    pango_layout_set_font_description(layout, font);
    pango_layout_set_text(layout, text, -1);
    pango_font_description_free(font);
    return layout;
}

/* Cuánto mide lo que se va a dibujar (la burbuja, según su palabra). */
static void measure(void)
{
    if (content != BUBBLE) {
        box_w = style.width;
        box_h = style.height;
        return;
    }
    cairo_surface_t *none = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 1, 1);
    cairo_t *cr = cairo_create(none);
    PangoLayout *layout = text_layout(cr, bubble.font, bubble.text, shown_offer);
    int w, h;
    pango_layout_get_pixel_size(layout, &w, &h);
    g_object_unref(layout);
    cairo_destroy(cr);
    cairo_surface_destroy(none);
    box_h = bubble.height;
    close_w = box_h * 0.95;
    box_w = box_h * 0.4 + w + close_w;
}

static void set_color(cairo_t *cr, struct rgba c) { cairo_set_source_rgba(cr, c.r, c.g, c.b, c.a); }

static void round_rect(cairo_t *cr, double x, double y, double w, double h, double radius)
{
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + w - radius, y + radius, radius, -M_PI / 2, 0);
    cairo_arc(cr, x + w - radius, y + h - radius, radius, 0, M_PI / 2);
    cairo_arc(cr, x + radius, y + h - radius, radius, M_PI / 2, M_PI);
    cairo_arc(cr, x + radius, y + radius, radius, M_PI, 3 * M_PI / 2);
    cairo_close_path(cr);
}

/* La pastilla de Bloq Mayús: redonda en los dos lados y el glifo, centrado
 * por su tinta (como Icon con centerInk). */
static void draw_pill(cairo_t *cr, double x, double y)
{
    round_rect(cr, x, y, box_w, box_h, box_h / 2);
    cairo_set_source_rgba(cr, style.r, style.g, style.b, style.a);
    cairo_fill(cr);

    PangoLayout *layout = text_layout(cr, style.font, style.icon, style.glyph);
    PangoRectangle ink;
    pango_layout_get_pixel_extents(layout, &ink, NULL);
    cairo_move_to(cr, x + (box_w - ink.width) / 2.0 - ink.x,
                  y + (box_h - ink.height) / 2.0 - ink.y);
    cairo_set_source_rgba(cr, 1, 1, 1, 1);
    pango_cairo_show_layout(cr, layout);
    g_object_unref(layout);
}

/* La burbuja de la corrección, como la de macOS: la palabra buena en el color
 * de acento y una × para rechazarla. */
static void draw_bubble(cairo_t *cr, double x, double y)
{
    const double radius = box_h * 0.3;

    /* La sombra: capas muy tenues, cada una más chica. */
    for (int i = (int)SHADOW; i > 0; i -= 2) {
        const double grow = i * 0.7;
        round_rect(cr, x - grow, y - grow + 2, box_w + grow * 2, box_h + grow * 2, radius + grow);
        cairo_set_source_rgba(cr, 0, 0, 0, 0.035);
        cairo_fill(cr);
    }

    round_rect(cr, x, y, box_w, box_h, radius);
    set_color(cr, bubble.bg);
    cairo_fill(cr);
    round_rect(cr, x + 0.5, y + 0.5, box_w - 1, box_h - 1, radius - 0.5);
    set_color(cr, bubble.border);
    cairo_set_line_width(cr, 1);
    cairo_stroke(cr);

    PangoLayout *layout = text_layout(cr, bubble.font, bubble.text, shown_offer);
    int w, h;
    pango_layout_get_pixel_size(layout, &w, &h);
    cairo_move_to(cr, x + box_h * 0.4, y + (box_h - h) / 2.0);
    if (shown_undo)     /* tu palabra, no una propuesta: sin el color de acento */
        cairo_set_source_rgba(cr, bubble.close.r, bubble.close.g, bubble.close.b, 0.92);
    else
        set_color(cr, bubble.ink);
    pango_cairo_show_layout(cr, layout);
    g_object_unref(layout);

    const double arm = box_h * 0.12, cx = x + box_w - close_w / 2, cy = y + box_h / 2;
    if (shown_undo) {
        /* La flecha de deshacer (↩): la punta a la izquierda, el trazo hacia
         * la derecha y la vuelta hacia arriba. */
        const double a = box_h * 0.19, turn = a * 0.5, ly = cy + turn, lx = cx - a, bend = cx + a - turn;
        cairo_move_to(cr, lx + turn * 0.9, ly - turn * 0.9);
        cairo_line_to(cr, lx, ly);
        cairo_line_to(cr, lx + turn * 0.9, ly + turn * 0.9);
        cairo_move_to(cr, lx, ly);
        cairo_line_to(cr, bend, ly);
        cairo_arc_negative(cr, bend, ly - turn, turn, M_PI / 2, -M_PI / 2);
        cairo_line_to(cr, cx - a * 0.2, ly - turn * 2);
        cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND);
    } else {
        cairo_move_to(cr, cx - arm, cy - arm);
        cairo_line_to(cr, cx + arm, cy + arm);
        cairo_move_to(cr, cx + arm, cy - arm);
        cairo_line_to(cr, cx - arm, cy + arm);
    }
    set_color(cr, bubble.close);
    cairo_set_line_width(cr, 1.5);
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND);
    cairo_stroke(cr);
}

static void buffer_release(void *data, struct wl_buffer *buffer)
{
    wl_buffer_destroy(buffer);
}
static const struct wl_buffer_listener buffer_listener = { buffer_release };

static void frame_done(void *data, struct wl_callback *cb, uint32_t time);
static const struct wl_callback_listener frame_listener = { frame_done };

static void draw(double scale, double opacity)
{
    measure();
    const int lw = logical_w(), lh = logical_h();
    const int bw = lw * buffer_scale, bh = lh * buffer_scale;
    const int stride = bw * 4, size = stride * bh;

    int fd = memfd_create("caps-caret", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, size) < 0) {
        if (fd >= 0)
            close(fd);
        return;
    }
    void *pixels = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (pixels == MAP_FAILED) {
        close(fd);
        return;
    }

    cairo_surface_t *target = cairo_image_surface_create_for_data(
        pixels, CAIRO_FORMAT_ARGB32, bw, bh, stride);
    cairo_t *cr = cairo_create(target);
    cairo_scale(cr, buffer_scale, buffer_scale);
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR);
    cairo_paint(cr);
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER);

    /* Normalmente Hyprland pone la emergente DEBAJO del cursor de texto: la
     * pastilla va arriba, a `below` del cursor, y crece desde su esquina de
     * arriba a la izquierda. Si abajo no cabía, la pone ENCIMA del cursor
     * (el cursor queda más abajo que la emergente): la pastilla va abajo y
     * crece desde su esquina de abajo. */
    const bool above = rect_y >= 0;
    double x0 = (rect_x > 0 ? rect_x : 0) + shift_x
        + (content == BUBBLE ? 7 : 0);      /* aire para la sombra de ese lado */
    if (x0 > lw - box_w)
        x0 = lw - box_w;
    const double y0 = above ? lh - style.below - box_h : style.below + shift_y;
    const double ox = x0, oy = above ? y0 + box_h : y0;
    box_x = x0;
    box_y = y0;

    cairo_push_group(cr);
    cairo_translate(cr, ox, oy);
    cairo_scale(cr, scale, scale);
    cairo_translate(cr, -ox, -oy);

    if (content == BUBBLE)
        draw_bubble(cr, x0, y0);
    else
        draw_pill(cr, x0, y0);

    cairo_pop_group_to_source(cr);
    cairo_paint_with_alpha(cr, opacity);

    cairo_destroy(cr);
    cairo_surface_destroy(target);
    munmap(pixels, size);

    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, size);
    struct wl_buffer *buffer = wl_shm_pool_create_buffer(pool, 0, bw, bh, stride,
                                                         WL_SHM_FORMAT_ARGB8888);
    wl_buffer_add_listener(buffer, &buffer_listener, NULL);
    wl_shm_pool_destroy(pool);
    close(fd);

    /* La pastilla nunca recibe el ratón: un clic pasa a la app de abajo. La
     * burbuja sí, solo en lo que se ve de ella. */
    struct wl_region *region = wl_compositor_create_region(compositor);
    if (content == BUBBLE && opacity > 0 && phase != CLOSING)
        wl_region_add(region, (int)x0, (int)y0, (int)box_w, (int)box_h);
    wl_surface_set_input_region(surface, region);
    wl_region_destroy(region);

    wl_surface_set_buffer_scale(surface, buffer_scale);
    wl_surface_attach(surface, buffer, 0, 0);
    wl_surface_damage_buffer(surface, 0, 0, bw, bh);
}

static void stop_im(void);

/* Dibuja el cuadro que toca según la fase, y pide el siguiente mientras
 * haya animación. */
static void render(void)
{
    if (!surface)
        return;
    if (phase == HIDDEN) {
        wl_surface_attach(surface, NULL, 0, 0);
        wl_surface_commit(surface);
        return;
    }

    const double t = now_ms() - phase_start;
    double scale = 1, opacity = 1;

    if (phase == OPENING) {
        const double p = fmin(1, t / style.open_ms);
        scale = 0.4 + 0.6 * out_back(p, style.overshoot);
        opacity = fmin(1, t / (style.open_ms / 2.0));
        if (p >= 1)
            phase = OPEN;
    } else if (phase == CLOSING) {
        const double p = fmin(1, t / style.close_ms);
        scale = 1 - 0.6 * p * p * p;
        opacity = 1 - p;
        if (p >= 1) {
            /* Ya no se ve. Si no hace falta para nada más, soltar el lugar
             * de método de entrada. */
            phase = HIDDEN;
            content = NOTHING;
            if (want_im()) {
                wl_surface_attach(surface, NULL, 0, 0);
                wl_surface_commit(surface);
            } else {
                stop_im();
            }
            return;
        }
    }

    draw(scale, opacity);
    if ((phase == OPENING || phase == CLOSING) && !frame_cb) {
        frame_cb = wl_surface_frame(surface);
        wl_callback_add_listener(frame_cb, &frame_listener, NULL);
    }
    wl_surface_commit(surface);
}

static void frame_done(void *data, struct wl_callback *cb, uint32_t time)
{
    wl_callback_destroy(cb);
    frame_cb = NULL;
    render();
}

/* La emergente está puesta vacía, solo para saber dónde está el cursor; y ya
 * se intentó en este campo. */
static bool probing, field_probed;

/* Lo que toca enseñar: Bloq Mayús manda (con él no se corrige). */
static enum content wanted(void)
{
    if (!active)
        return NOTHING;
    if (caps)
        return hidden ? NOTHING : PILL;
    return offer[0] ? BUBBLE : NOTHING;
}

/* ¿Se debe ver? Con algo que enseñar, en un campo de texto activo y sabiendo
 * dónde está su cursor. */
static void update(void)
{
    const enum content next = wanted();
    const bool want = next != NOTHING && caret_known();
    say_caret(want && next == PILL);

    /* Hyprland solo dice dónde está el cursor (text_input_rectangle) cuando
     * la emergente ya tiene algo dibujado: es al colocarla que lo calcula.
     * Mientras no se sabe, se enseña vacía (transparente, y sin recibir el
     * ratón): no se ve, pero así llega el rectángulo. */
    if (active && (caps || next != NOTHING || (spelling && correcting && !paused && !field_probed))
        && !caret_known() && surface && phase == HIDDEN) {
        draw(1, 0);
        wl_surface_commit(surface);
        probing = field_probed = true;
    }

    if (want && (phase == HIDDEN || phase == CLOSING || next != content)) {
        content = next;
        if (next == BUBBLE) {
            snprintf(shown_offer, sizeof shown_offer, "%s", offer);
            shown_undo = offer_undo;
        }
        phase = OPENING;
        phase_start = now_ms();
        render();
    } else if (!want && phase != HIDDEN) {
        if (active && (!caps || content == BUBBLE)) {
            /* Se apagó Bloq Mayús, o ya no hay nada que corregir: se va con
             * su animación. */
            if (phase != CLOSING) {
                phase = CLOSING;
                phase_start = now_ms();
                render();
            }
        } else {
            /* Dejó el campo de texto: Hyprland ya esconde la emergente. */
            phase = HIDDEN;
            render();
        }
    } else if (want) {
        if (next == BUBBLE) {
            snprintf(shown_offer, sizeof shown_offer, "%s", offer);
            shown_undo = offer_undo;
        }
        render();   /* el cursor se movió o cambió el aspecto */
    }

    /* Nada que enseñar ni animar y sin autocorrección: soltar el lugar de
     * método de entrada ya (si se estaba viendo, lo suelta el final del
     * cierre). */
    if (!want_im() && phase == HIDDEN && im)
        stop_im();
}

/* ── La autocorrección ── */

/* Cuántos `done` han llegado: el commit lo tiene que decir. */
static uint32_t serial;

/* El campo de texto activo, según lo cuenta la app. `before` es lo escrito
 * hasta el cursor (solo el final: no hace falta más) y `after`, un poco de lo
 * que sigue. En `before` los espacios duros son espacios: los navegadores
 * ponen uno al final de lo que escribes. `raw` es tal cual, porque lo que se
 * borra se cuenta en los bytes de la app. */
#define KEEP 400
static struct {
    char raw[KEEP + 1];
    char before[KEEP + 1], after[64];
    char old_before[KEEP + 1], old_after[64];
    bool fresh;         /* llegó texto en este `done` */
    bool known;         /* `old_*` ya vale: se puede comparar */
    bool selecting;
    bool tells_cause;   /* la app dice quién cambió el texto */
    bool renewed;       /* el campo cambió sin que se notara en `active` */
    bool off;           /* aquí no: el cambio no salió como debía */
    bool chromium;      /* el campo es de una app de la familia Chromium (ver ack) */
    double calm_until;  /* hasta cuándo no corregir (ms; ver `doubt`) */
    uint32_t hint, purpose;
} field;

/* La corrección recién hecha: para comprobar que la app la hizo bien, y para
 * deshacerla con Retroceso. */
static struct {
    bool pending;       /* falta ver el resultado */
    int waits;          /* cuántos avisos raros se han tolerado */
    bool undoable;
    double undo_until;          /* Retroceso la deshace hasta esta hora (ms) */
    char was[128], now[128];    /* la que escribiste y la buena */
    char tail[KEEP + 1];        /* cómo debe quedar `before` */
    char stale[KEEP + 1];       /* cómo estaba antes del cambio */
    char after[64];             /* lo que había después del cursor */
} fix;

/* Deshacer en dos pasos, como en el iPhone. Antes un Retroceso justo después
 * de una corrección devolvía tu palabra sin más, y uno dado por error te
 * dejaba la errata. Ahora el primero solo lo OFRECE: sale la burbuja con lo
 * que escribiste y una flecha. Otro Retroceso, o un clic en ella, lo acepta;
 * cualquier otra cosa (seguir escribiendo, mover el cursor, UNDO_MS sin hacer
 * nada) la quita y la corrección se queda.
 *
 * Ese segundo Retroceso tiene que ser un toque: dejar la tecla apretada para
 * borrar de corrido manda muchos seguidos, y cambiar la palabra en medio se
 * cruzaba con lo que la app iba borrando. Por eso se espera UNDO_PAUSE: si en
 * ese rato llega otro cambio, estás borrando y no se deshace nada. */
#define UNDO_MS 5000
#define UNDO_PAUSE 140
static struct {
    bool offered;           /* la burbuja con tu palabra está a la vista */
    double until;           /* hasta cuándo (ms) */
    double confirm_at;      /* llegó el segundo Retroceso: deshacer a esta hora (0 = no) */
    size_t gone;            /* los bytes que ese Retroceso ya borró */
    size_t closing;         /* los bytes de signos pegados a la palabra */
    char text[KEEP + 1];    /* cómo quedó `before` con la buena, sin el espacio */
} undo;

static double offer_at;             /* cuándo enseñar `offer_next` (0 = nada) */
#ifdef WITH_AUTOCORRECT
static char offer_next[128];

static void offer_clear(void)
{
    offer_at = 0;
    offer_undo = false;
    undo.offered = false;
    undo.confirm_at = 0;
    if (offer[0]) {
        offer[0] = 0;
        update();
    }
}

#endif

static void field_reset(void)
{
    memset(&field, 0, sizeof field);
    memset(&fix, 0, sizeof fix);
    memset(&undo, 0, sizeof undo);
    offer_at = 0;
    offer_undo = false;
    offer[0] = 0;
}

/* Copia el final de un texto sin partir una letra UTF-8. */
static void copy_tail(char *out, size_t keep, const char *text, size_t n)
{
    if (n > keep) {
        text += n - keep;
        n = keep;
        while (n && (*text & 0xc0) == 0x80)
            text++, n--;
    }
    memcpy(out, text, n);
    out[n] = 0;
}

static void field_text(const char *text, uint32_t cursor, uint32_t anchor)
{
    const size_t n = strlen(text);
    if (cursor > n)
        cursor = n;
    copy_tail(field.raw, KEEP, text, cursor);
    char *to = field.before;
    for (const char *s = field.raw; *s; s++) {
        if ((unsigned char)s[0] == 0xc2 && (unsigned char)s[1] == 0xa0)
            s++, *to++ = ' ';
        else
            *to++ = *s;
    }
    *to = 0;
    size_t rest = n - cursor;
    if (rest > sizeof field.after - 1)
        rest = sizeof field.after - 1;
    memcpy(field.after, text + cursor, rest);
    field.after[rest] = 0;
    field.selecting = cursor != anchor;
    field.fresh = true;
}

#ifdef WITH_AUTOCORRECT

/* ¿Los dos textos terminan igual? Si están completos se comparan enteros;
 * recortados a KEEP, solo el final. */
static bool same(const char *a, size_t na, const char *b, size_t nb)
{
    if (na < KEEP - 16 && nb < KEEP - 16)
        return na == nb && !memcmp(a, b, na);
    const size_t n = 80;
    return na >= n && nb >= n && !memcmp(a + na - n, b + nb - n, n);
}

/* Cuántos bytes de `raw` son los últimos `n` de `before`. */
static size_t raw_bytes(size_t n)
{
    const size_t all = strlen(field.raw);
    size_t at = all;
    while (n-- && at)
        at -= at > 1 && (unsigned char)field.raw[at - 2] == 0xc2
              && (unsigned char)field.raw[at - 1] == 0xa0 ? 2 : 1;
    return all - at;
}

/* Cambia los últimos `bytes` de lo escrito por `text`. */
static void replace(size_t bytes, const char *text)
{
    debug("replace: borrar %zu bytes antes del cursor y escribir «%s» (cree que antes hay «…%s»)",
          raw_bytes(bytes), text, field.before + (strlen(field.before) > 40 ? strlen(field.before) - 40 : 0));
    zwp_input_method_v2_delete_surrounding_text(im, raw_bytes(bytes), 0);
    /* En el protocolo viejo (text-input-v1, algunas apps Chromium) Hyprland
     * manda el texto nuevo ANTES de lo que hay que borrar, y la palabra
     * quedaría doble. No se puede saber qué protocolo usa la app, pero las que
     * dicen quién cambió el texto usan el nuevo: a las demás se les manda en
     * dos pasos, que sale bien en los dos (el precio: dos Ctrl+Z). */
    if (!field.tells_cause)
        zwp_input_method_v2_commit(im, serial);
    zwp_input_method_v2_commit_string(im, text);
    zwp_input_method_v2_commit(im, serial);

    const size_t n = strlen(field.before);
    strcpy(fix.stale, field.before);
    strcpy(fix.after, field.after);
    char whole[KEEP * 2];
    snprintf(whole, sizeof whole, "%.*s%s", (int)(n - bytes), field.before, text);
    copy_tail(fix.tail, KEEP, whole, strlen(whole));
    fix.pending = true;
    fix.waits = 0;
}

static void learn(const char *word)
{
    ac_learn(word);
    /* Solo son letras y apóstrofos: no hay nada que escapar. */
    char line[200];
    snprintf(line, sizeof line, "{\"learned\": \"%s\"}", word);
    emit(line);
}

/* ¿Esta clase de campo se corrige? Texto normal, y nada que la app marque
 * como secreto. */
static bool field_allows(void)
{
    return spelling && correcting && !paused && !caps && !field.off && !field.chromium && !field.selecting
        && field.purpose == PURPOSE_NORMAL
        && !(field.hint & (HINT_HIDDEN_TEXT | HINT_SENSITIVE_DATA));
}

/* La última palabra de un texto que termina en ella. Devuelve dónde empieza,
 * o −1 si lo que hay no es una palabra suelta (parte de una dirección, un
 * correo, una ruta, @alguien…). */
static int last_word(const char *text, size_t n, char *word, size_t size, bool *starts)
{
    /* Dónde empieza el último trozo sin espacios. */
    size_t chunk = n;
    while (chunk && !strchr(" \n\t", text[chunk - 1]))
        chunk--;
    /* Puede abrir con signos: ¿ ¡ ( " ' « “ */
    const char *s = text + chunk;
    for (;;) {
        const char *next = s;
        const unsigned c = ac_next(&next);
        if (!(c == 0xbf || c == 0xa1 || c == '(' || c == '"' || c == '\'' || c == 0xab
              || c == 0x201c || c == 0x2018 || c == '*' || c == '-') || next > text + n)
            break;
        s = next;
    }
    const char *begin = s;
    if (begin >= text + n || (size_t)(text + n - begin) >= size)
        return -1;
    for (const char *p = begin; p < text + n;) {
        const unsigned c = ac_next(&p);
        if (!ac_is_letter(c) && c != '\'' && c != 0x2019)
            return -1;
    }
    memcpy(word, begin, text + n - begin);
    word[text + n - begin] = 0;

    /* ¿Empieza oración? Al principio, tras un salto, o tras . ? ! */
    size_t back = chunk;
    while (back && text[back - 1] == ' ')
        back--;
    *starts = back == 0 || strchr("\n.?!", text[back - 1]) || begin > text + chunk;
    return begin - text;
}

/* Lo que va pegado al final de una palabra y no la cambia. */
static size_t skip_closing(const char *text, size_t n)
{
    for (;;) {
        if (n && strchr(",.;:!?)\"", text[n - 1]))
            n--;
        else if (n > 1 && (unsigned char)text[n - 2] == 0xc2 && (unsigned char)text[n - 1] == 0xbb)
            n -= 2;     /* » */
        else
            return n;
    }
}

/* Las que regresaste con Retroceso. No se guardan como aprendidas (eso es la
 * ×): casi siempre el Retroceso es porque la corrección no era la que
 * querías («tfos» → «tos», querías «todos»), no porque tu palabra esté bien,
 * y guardarlas llenaba la lista de erratas que ya nunca se corregían. Solo
 * se dejan en paz mientras viva el programa, para no volver a cambiarte la
 * misma palabra al terminar de arreglarla. */
#define SPARED 32
static char spared[SPARED][128];
static int spared_next;

static void spare(const char *word)
{
    snprintf(spared[spared_next], sizeof spared[0], "%s", word);
    spared_next = (spared_next + 1) % SPARED;
}

static bool is_spared(const char *word)
{
    for (int i = 0; i < SPARED; i++)
        if (spared[i][0] && !strcmp(spared[i], word))
            return true;
    return false;
}

static bool correction_for(size_t end, char *word, char *fixed, size_t size, int *start)
{
    bool starts;
    *start = last_word(field.before, end, word, size, &starts);
    if (*start < 0 || is_spared(word))
        return false;
    char context[KEEP + 1];
    memcpy(context, field.before, *start);
    context[*start] = 0;
    return ac_correct(word, context, starts, fixed, size);
}

/* Lo tecleado después de pedir el cambio, si el cambio no se hizo: GTK lo
 * descarta (bien hecho) cuando ya escribiste otra letra. NULL si no es eso,
 * o si no tecleaste nada. */
static const char *typed_since(void)
{
    const size_t n = strlen(field.before), was = strlen(fix.stale);
    for (size_t extra = 1; extra <= 24 && extra <= n; extra++)
        if (same(field.before, n - extra, fix.stale, was))
            return field.before + n - extra;
    return NULL;
}

/* Un cambio salió dudoso (ver abajo): ya no se sabe bien qué hay antes del
 * cursor. Nada de corregir hasta que pares de teclear un segundo. */
static void doubt(void)
{
    fix.pending = fix.undoable = false;
    field.calm_until = now_ms() + 1000;
}

static void field_changed(void)
{
    if (field.known && !strcmp(field.before, field.old_before) && !strcmp(field.after, field.old_after)
        && !fix.pending)
        return;     /* la app lo repite sin que haya cambiado nada */

    char old_before[KEEP + 1], old_after[64];
    const bool known = field.known;
    strcpy(old_before, field.old_before);
    strcpy(old_after, field.old_after);
    strcpy(field.old_before, field.before);
    strcpy(field.old_after, field.after);
    field.known = true;

    if (!field_allows()) {
        fix.undoable = fix.pending = false;
        offer_clear();
        return;
    }

    /* ¿Ya hizo la app el cambio que se le pidió? El cambio se pide UNA vez y
     * aquí solo se mira qué pasó: nunca se vuelve a pedir. Zen cambia la
     * palabra al momento, pero sigue contando el texto de antes hasta la
     * tecla siguiente; eso se leía como "no lo hizo", se pedía otra vez y se
     * hacía DOS veces: el segundo borraba de más, «Me ggustaría». Mejor una
     * palabra sin corregir que texto roto. */
    if (fix.pending) {
        const size_t n = strlen(field.before), t = strlen(fix.tail), w = strlen(fix.stale);
        /* Moviste el cursor (cambió lo que hay después): desde aquí no se
         * puede comprobar. Zen lo aplica igual en su sitio, no donde estás. */
        if (strcmp(field.after, fix.after)) {
            debug("check: moviste el cursor, ya no se comprueba");
            doubt();
            return;
        }
        if (same(field.before, n, fix.tail, t)) {
            debug("check: el cambio quedó bien");
            fix.pending = false;
            return;
        }
        /* Sigue como antes: la app aún no lo hace, o no lo cuenta (Zen). */
        if (same(field.before, n, fix.stale, w)) {
            debug("check: todavía el texto de antes, esperando");
            return;
        }
        /* Lo hizo y ya escribiste más (Zen lo cuenta junto con esa tecla). */
        for (size_t extra = 1; extra <= 24 && extra <= n; extra++)
            if (same(field.before, n - extra, fix.tail, t)) {
                debug("check: quedó bien y escribiste «%s» después", field.before + n - extra);
                fix.pending = fix.undoable = false;
                return;
            }
        /* Lo aplicó y borraste justo después: puede ser Retroceso para
         * deshacerlo, que se mira abajo. */
        bool erased = false;
        for (size_t k = 1; k <= 2 && k <= t && !erased; k++)
            erased = same(field.before, n, fix.tail, t - k);
        if (erased) {
            debug("check: quedó bien y borraste después");
            fix.pending = false;
        } else if (typed_since()) {
            /* El texto de antes más lo que escribiste: la app lo tiró (GTK lo
             * hace si ya escribiste otra letra). Se queda sin corregir. */
            debug("check: la app no lo hizo y ya escribiste «%s»: se deja así", typed_since());
            doubt();
            return;
        } else if (++fix.waits <= 3) {
            debug("check: no coincide (espera %d)", fix.waits);
            return;     /* el paso de en medio: ya borró y falta escribir */
        } else {
            debug("check: BROKEN, se esperaba «…%s»", fix.tail + (t > 40 ? t - 40 : 0));
            fix.pending = fix.undoable = false;
            field.off = true;
            offer_clear();
            emit("{\"broken\": true}");
            return;
        }
    }

    const size_t n = strlen(field.before), was = strlen(old_before);

    /* La burbuja de deshacer está a la vista (ver `undo`). */
    if (undo.offered) {
        const size_t e = strlen(undo.text);
        size_t k = 1;       /* la última letra, entera */
        while (k < e && k < 4 && (undo.text[e - k] & 0xc0) == 0x80)
            k++;
        if (!undo.confirm_at && known && e > k && !strcmp(field.after, old_after)
            && same(field.before, n, undo.text, e - k)) {
            debug("undo: segundo Retroceso, se espera %d ms por si sigues borrando", UNDO_PAUSE);
            undo.confirm_at = now_ms() + UNDO_PAUSE;
            undo.gone = k;
            return;
        }
        debug("undo: %s, la corrección se queda", undo.confirm_at ? "sigues borrando" : "hiciste otra cosa");
        offer_clear();
    }

    /* Retroceso justo después de corregir: ofrecer la que escribiste. Solo
     * en los primeros segundos: más tarde es que estás editando otra cosa
     * (se vio un Retroceso 13 s después que deshizo «coordinación»). */
    if (fix.undoable && now_ms() >= fix.undo_until)
        fix.undoable = false;
    if (fix.undoable) {
        fix.undoable = false;
        char expected[KEEP + 1];
        strcpy(expected, fix.tail);
        const size_t e = strlen(expected);
        if (e && expected[e - 1] == ' ') {
            expected[e - 1] = 0;
            const size_t closing = e - 1 - skip_closing(expected, e - 1);
            if (known && same(field.before, n, expected, e - 1)) {
                debug("undo: Retroceso tras corregir, se ofrece «%s»", fix.was);
                offer_clear();
                snprintf(undo.text, sizeof undo.text, "%s", expected);
                undo.closing = closing;
                undo.until = now_ms() + UNDO_MS;
                undo.offered = true;
                snprintf(offer, sizeof offer, "%s", fix.was);
                offer_undo = true;
                update();
                return;
            }
        }
    }

    if (now_ms() < field.calm_until) {
        field.calm_until = now_ms() + 1000;     /* sigues tecleando */
        offer_clear();
        return;
    }

    /* Solo cuenta lo que se está escribiendo: ni mover el cursor, ni pegar, ni
     * deshacer. Es decir, lo de después no cambió, y lo de antes creció (o
     * bajó) un par de letras. */
    bool typed = false, erased = false;
    if (known && !strcmp(field.after, old_after))
        for (size_t k = 1; k <= 6 && !typed && !erased; k++) {
            typed = k <= n && same(field.before, n - k, old_before, was);
            erased = k <= 2 && k <= was && same(field.before, n, old_before, was - k);
        }
    if (!typed && !erased) {
        offer_clear();
        return;
    }

    char word[128], fixed[128];
    int start;

    /* Terminaste la palabra con un espacio: cambiarla. */
    if (typed && field.before[n - 1] == ' ') {
        offer_clear();
        const size_t end = skip_closing(field.before, n - 1);
        /* El espacio tiene que ser de ahora y pegado a la palabra. */
        if (!end || field.before[end - 1] == ' ' || n - end > 16 || !caret_known())
            return;
        if (!correction_for(end, word, fixed, sizeof word, &start))
            return;
        char text[160];
        snprintf(text, sizeof text, "%s%s", fixed, field.before + end);
        replace(n - start, text);
        strcpy(fix.was, word);
        strcpy(fix.now, fixed);
        fix.undoable = true;
        fix.undo_until = now_ms() + 3000;
        return;
    }

    /* A media palabra (sin letras pegadas después): ofrecer la buena. */
    const char *after = field.after;
    if (ac_is_letter(ac_next(&after)) || !correction_for(n, word, fixed, sizeof word, &start)) {
        offer_clear();
        return;
    }
    if (ac_is_prefix(word) && strcmp(fixed, offer)) {
        /* Puede que no hayas terminado («gustar…»): esperar a que pares. */
        offer_clear();
        strcpy(offer_next, fixed);
        offer_at = now_ms() + 450;
        return;
    }
    offer_at = 0;
    strcpy(offer, fixed);
    update();
}

static void offer_due(void)
{
    offer_at = 0;
    strcpy(offer, offer_next);
    update();
}

/* Devuelve la palabra que escribiste. `gone`: los bytes de la buena que ya
 * borró el Retroceso que lo pidió (0 si fue un clic). */
static void undo_apply(size_t gone)
{
    const size_t e = strlen(undo.text), bytes = strlen(fix.now) + undo.closing;
    char back[160];
    snprintf(back, sizeof back, "%s%s", fix.was, undo.text + e - undo.closing);
    spare(fix.was);
    offer_clear();
    if (bytes > gone)
        replace(bytes - gone, back);
}

/* Pasó UNDO_PAUSE desde el segundo Retroceso sin más cambios, o se acabó el
 * tiempo de la burbuja. */
static void undo_due(void)
{
    if (undo.confirm_at && now_ms() >= undo.confirm_at && im && active && !fix.pending)
        undo_apply(undo.gone);
    else
        offer_clear();
}

/* Clic en la burbuja de deshacer. */
static void undo_accept(void)
{
    const size_t n = strlen(field.before), e = strlen(undo.text);
    if (im && active && !fix.pending && undo.offered && !undo.confirm_at && same(field.before, n, undo.text, e))
        undo_apply(0);
    else
        offer_clear();
}

/* Clic en la palabra de la burbuja. */
static void offer_accept(void)
{
    char word[128], fixed[128];
    int start;
    const size_t n = strlen(field.before);
    if (im && active && !fix.pending && correction_for(n, word, fixed, sizeof word, &start)) {
        replace(n - start, fixed);
        fix.undoable = false;
    }
    offer_clear();
}

/* Clic en la ×: aprenderla. */
static void offer_reject(void)
{
    char word[128];
    bool starts;
    if (last_word(field.before, strlen(field.before), word, sizeof word, &starts) >= 0)
        learn(word);
    offer_clear();
}

#else

static void field_changed(void) {}
static void offer_due(void) { offer_at = 0; }
static void undo_due(void) {}
static void undo_accept(void) {}
static void offer_accept(void) {}
static void offer_reject(void) {}

#endif


/* ── El método de entrada ── */

/* Solo para la depuración: qué app es, según Hyprland (el método de entrada
 * no lo sabe). */
static void debug_window(void)
{
    if (!debug_log)
        return;
    char line[256] = "";
    FILE *p = popen("hyprctl activewindow -j 2>/dev/null | grep -m1 '\"class\"'", "r");
    if (p) {
        if (!fgets(line, sizeof line, p))
            line[0] = 0;
        pclose(p);
    }
    line[strcspn(line, "\n")] = 0;
    debug("activate, ventana:%s", line);
}

/* El pid de la ventana activa, según Hyprland (el método de entrada no sabe
 * de quién es el campo). Se le pregunta por su socket, sin lanzar nada; si no
 * contesta enseguida, 0. */
static int active_pid(void)
{
    const char *dir = getenv("XDG_RUNTIME_DIR"), *instance = getenv("HYPRLAND_INSTANCE_SIGNATURE");
    struct sockaddr_un addr = { .sun_family = AF_UNIX };
    if (!dir || !instance
        || snprintf(addr.sun_path, sizeof addr.sun_path, "%s/hypr/%s/.socket.sock", dir, instance)
           >= (int)sizeof addr.sun_path)
        return 0;
    const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0)
        return 0;
    const struct timeval wait = { .tv_usec = 150000 };
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, sizeof wait);
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &wait, sizeof wait);
    int pid = 0;
    static const char ask[] = "j/activewindow";
    if (!connect(fd, (struct sockaddr *)&addr, sizeof addr) && write(fd, ask, sizeof ask - 1) > 0) {
        char reply[16384];
        size_t got = 0;
        ssize_t n;
        while (got < sizeof reply - 1 && (n = read(fd, reply + got, sizeof reply - 1 - got)) > 0)
            got += n;
        reply[got] = 0;
        const char *at = strstr(reply, "\"pid\":");
        if (at)
            pid = atoi(at + 6);
    }
    close(fd);
    return pid;
}

/* ¿Ese proceso es de la familia Chromium (Chrome, Brave, Code y los demás
 * Electron)? Todos llevan junto a su programa los mismos archivos de datos.
 * Se mira dentro de la raíz del proceso: en Flatpak el programa está en una
 * carpeta que desde fuera no existe. */
static bool chromium_pid(int pid)
{
    static int known_pid;
    static bool known;
    if (pid <= 0)
        return false;
    if (pid == known_pid)
        return known;
    char link[64], exe[PATH_MAX], path[PATH_MAX + 96];
    snprintf(link, sizeof link, "/proc/%d/exe", pid);
    const ssize_t n = readlink(link, exe, sizeof exe - 1);
    bool yes = false;
    char *slash = NULL;
    if (n > 0) {
        exe[n] = 0;
        slash = strrchr(exe, '/');
    }
    if (slash) {
        static const char *const marks[] = { "icudtl.dat", "v8_context_snapshot.bin", "snapshot_blob.bin" };
        *slash = 0;
        for (size_t i = 0; i < sizeof marks / sizeof *marks && !yes; i++) {
            snprintf(path, sizeof path, "/proc/%d/root%s/%s", pid, exe, marks[i]);
            yes = !access(path, F_OK);
        }
    }
    known_pid = pid;
    known = yes;
    return yes;
}

/* El acuse. Chromium (Chrome, Code y los demás Electron) no cuenta ni dónde
 * está su cursor ni qué hay escrito hasta que el compositor le contesta
 * `done`, y Hyprland solo se lo manda cuando el método de entrada confirma
 * algo (commit). Un método de entrada de verdad confirma a cada rato; este,
 * solo al corregir una palabra. Así que esas apps se quedaban esperando para
 * siempre, y de ahí el cuadro de 500×500 de caret_known.
 *
 * Por eso, en esas apps, cada `done` se contesta con una confirmación vacía:
 * no cambia nada, solo reciben su acuse y sueltan lo que tenían guardado. Hay
 * que contestarlos todos: cada vez que la app cuenta algo, vuelve a esperar.
 *
 * SOLO a ellas (field.chromium, que se mira al activarse el campo). Las demás
 * no lo necesitan, y a alguna le hace daño: Warp (winit) toma un `done` vacío
 * por "pon aquí un texto en composición vacío" y con eso borra lo que tengas
 * seleccionado.
 *
 * En esas mismas apps no se autocorrige (field_allows): antes del acuse no se
 * veía su texto, y aplican el cambio con una tecla de retraso si van lentas,
 * con lo que el borrado cae sobre otras letras. Pendiente de hacerlo bien.
 *
 * El freno: una app que contestara cada acuse con otro aviso haría un bucle
 * sin fin. Ninguna conocida lo hace, pero si pasan de ACK_MAX en un segundo
 * (dejar una tecla apretada da unos cien), en ese campo ya no se contesta
 * más: se queda como antes de que existiera el acuse. */
#define ACK_MAX 240
static double ack_since;
static int ack_count;
static bool ack_off;

static void ack(void)
{
    if (!field.chromium || ack_off)
        return;
    const double now = now_ms();
    if (now - ack_since > 1000) {
        ack_since = now;
        ack_count = 0;
    }
    if (++ack_count > ACK_MAX) {
        ack_off = true;
        debug("acuse: más de %d por segundo, en este campo ya no se contesta", ACK_MAX);
        return;
    }
    zwp_input_method_v2_commit(im, serial);
}

static void im_activate(void *d, struct zwp_input_method_v2 *m)
{
    debug_window();
    /* Un campo nuevo: nada de lo que se sabía del anterior vale. */
    active_pending = true;
    ack_off = false;    /* un campo nuevo: el freno empieza de cero */
    ack_count = 0;
    field_reset();
    field.chromium = chromium_pid(active_pid());
    debug("activate: %s", field.chromium ? "familia Chromium, con acuse" : "sin acuse");
    field.renewed = true;
}
static void im_deactivate(void *d, struct zwp_input_method_v2 *m) { debug("deactivate"); active_pending = false; }
static void im_surrounding(void *d, struct zwp_input_method_v2 *m, const char *t, uint32_t c, uint32_t a)
{
    if (debug_log) {
        const size_t n = strlen(t), at = c > n ? n : c, from = at > 60 ? at - 60 : 0;
        debug("surrounding cursor=%u anchor=%u len=%zu «%.*s|%.*s»", c, a, n,
              (int)(at - from), t + from, (int)(n - at > 20 ? 20 : n - at), t + at);
    }
    field_text(t, c, a);
}
static void im_cause(void *d, struct zwp_input_method_v2 *m, uint32_t cause)
{
    debug("cause %u", cause);
    if (cause == CAUSE_OTHER)
        field.tells_cause = true;
}
static void im_content(void *d, struct zwp_input_method_v2 *m, uint32_t hint, uint32_t purpose)
{
    debug("content hint=%#x purpose=%u", hint, purpose);
    field.hint = hint;
    field.purpose = purpose;
}

static void im_done(void *d, struct zwp_input_method_v2 *m)
{
    serial++;
    debug("done %u%s", serial, field.fresh ? "" : " (sin texto nuevo)");
    if (active_pending != active) {
        active = active_pending;
        if (!active) {
            rect_h = 0;     /* el siguiente campo dirá dónde está */
            field_reset();
        }
        field_probed = false;
        update();
    } else if (field.renewed) {
        update();       /* se fue lo que se ofrecía en el campo anterior */
    }
    field.renewed = false;
    if (active && field.fresh) {
        field.fresh = false;
        field_changed();
    }
    if (active)
        ack();
}

static void im_unavailable(void *d, struct zwp_input_method_v2 *m)
{
    /* Ya hay otro método de entrada (fcitx5, ibus…): ese se queda. */
    emit("{\"error\": \"ya hay otro método de entrada (fcitx5, ibus): no habrá indicador de Bloq Mayús ni autocorrección\"}");
    blocked = true;
    stop_im();
}

static const struct zwp_input_method_v2_listener im_listener = {
    im_activate, im_deactivate, im_surrounding, im_cause, im_content, im_done, im_unavailable,
};

static void popup_rectangle(void *d, struct zwp_input_popup_surface_v2 *p,
                            int32_t x, int32_t y, int32_t w, int32_t h)
{
    /* Hyprland lo vuelve a mandar cada vez que la emergente cambia de
     * cuadro, aunque el cursor no se haya movido. Si se redibujara por cada
     * uno, el cuadro nuevo traería otro rectángulo igual, y así sin parar
     * (un bucle que se comía la CPU). Solo cuenta si cambió. */
    const bool same_place = x == rect_x && y == rect_y && w == rect_w && h == rect_h;
    /* Ya contestó: quitar la vacía. Hyprland no respeta que no reciba el
     * ratón, y se comería los clics de ese pedacito. */
    if (probing && phase == HIDDEN && !caps) {
        probing = false;
        wl_surface_attach(surface, NULL, 0, 0);
        wl_surface_commit(surface);
    }
    if (same_place)
        return;
    rect_x = x;
    rect_y = y;
    rect_w = w;
    rect_h = h;
    update();
}

static const struct zwp_input_popup_surface_v2_listener popup_listener = { popup_rectangle };

static void surface_enter(void *d, struct wl_surface *s, struct wl_output *o) {}
static void surface_leave(void *d, struct wl_surface *s, struct wl_output *o) {}
static void surface_scale(void *d, struct wl_surface *s, int32_t factor)
{
    /* La escala del monitor donde está (HiDPI): dibujar a esa resolución. */
    if (factor > 0 && factor != buffer_scale) {
        buffer_scale = factor;
        if (phase != HIDDEN)
            render();
    }
}
static void surface_transform(void *d, struct wl_surface *s, uint32_t t) {}
static const struct wl_surface_listener surface_listener = {
    surface_enter, surface_leave, surface_scale, surface_transform,
};

/* Ticks de la luz (120 ms) que faltan para darse por vencido esperando
 * `activate` y volver a registrarse. Hace falta en las apps GTK4 recién
 * abiertas (Ghostty): Hyprland solo les avisa que hay método de entrada
 * cuando aparece uno, ellas encienden su campo de texto, pero a ESE método de
 * entrada no le llega `activate`. A uno que se registra después sí, al
 * momento. Se reintenta una sola vez por cada vez que se enciende Bloq Mayús (o
 * la autocorrección, que también pasa al arrancar la shell). */
static int retry_ticks;
static bool retried;

static void start_im(void)
{
    if (im || blocked || !im_manager)
        return;
    retry_ticks = retried ? 0 : 2;
    serial = 0;
    im = zwp_input_method_manager_v2_get_input_method(im_manager, seat);
    zwp_input_method_v2_add_listener(im, &im_listener, NULL);

    surface = wl_compositor_create_surface(compositor);
    wl_surface_add_listener(surface, &surface_listener, NULL);
    struct wl_region *none = wl_compositor_create_region(compositor);
    wl_surface_set_input_region(surface, none);
    wl_region_destroy(none);

    popup = zwp_input_method_v2_get_input_popup_surface(im, surface);
    zwp_input_popup_surface_v2_add_listener(popup, &popup_listener, NULL);
}

static void stop_im(void)
{
    if (frame_cb) {
        wl_callback_destroy(frame_cb);
        frame_cb = NULL;
    }
    if (popup) {
        zwp_input_popup_surface_v2_destroy(popup);
        popup = NULL;
    }
    if (surface) {
        wl_surface_destroy(surface);
        surface = NULL;
    }
    if (im) {
        zwp_input_method_v2_destroy(im);
        im = NULL;
    }
    active = active_pending = false;
    rect_h = 0;
    phase = HIDDEN;
    content = NOTHING;
    field_reset();
    say_caret(false);
}

/* ── Bloq Mayús ── */

static glob_t leds;

/* CAPS_CARET_LEDS cambia qué archivo(s) leer: para probar sin apretar la
 * tecla (un archivo con 1 o 0 hace de luz). Sin ella, las de los teclados. */
static void rescan_leds(void)
{
    const char *pattern = getenv("CAPS_CARET_LEDS");
    globfree(&leds);
    memset(&leds, 0, sizeof leds);
    glob(pattern && *pattern ? pattern : "/sys/class/leds/*::capslock/brightness", 0, NULL, &leds);
}

static bool read_caps(void)
{
    for (size_t i = 0; i < leds.gl_pathc; i++) {
        FILE *f = fopen(leds.gl_pathv[i], "r");
        if (!f)
            continue;
        int value = 0;
        const bool lit = fscanf(f, "%d", &value) == 1 && value != 0;
        fclose(f);
        if (lit)
            return true;
    }
    return false;
}

static void poll_caps(void)
{
    static unsigned ticks;
    static bool first = true;
    /* Cada ~2 s, buscar teclados nuevos (Bluetooth). */
    if (++ticks % 16 == 0)
        rescan_leds();

    if (retry_ticks > 0 && --retry_ticks == 0 && im && !active && want_im()) {
        retried = true;
        stop_im();
        start_im();
    }

    const bool now = read_caps();
    if (now == caps && !first)
        return;
    first = false;
    caps = now;
    emit(caps ? "{\"caps\": true}" : "{\"caps\": false}");

    if (caps) {
        blocked = false;    /* a lo mejor el otro método de entrada ya se fue */
        retried = false;
        if (im && !active)
            retry_ticks = 2;
        start_im();
    }
    field_reset();      /* con Bloq Mayús no se corrige; al apagarlo, de cero */
    update();
}

/* ── Lo que manda la shell ── */

static void put_utf8(char *out, unsigned long cp)
{
    if (cp < 0x80) {
        out[0] = cp; out[1] = 0;
    } else if (cp < 0x800) {
        out[0] = 0xc0 | (cp >> 6); out[1] = 0x80 | (cp & 0x3f); out[2] = 0;
    } else if (cp < 0x10000) {
        out[0] = 0xe0 | (cp >> 12); out[1] = 0x80 | ((cp >> 6) & 0x3f);
        out[2] = 0x80 | (cp & 0x3f); out[3] = 0;
    } else {
        out[0] = 0xf0 | (cp >> 18); out[1] = 0x80 | ((cp >> 12) & 0x3f);
        out[2] = 0x80 | ((cp >> 6) & 0x3f); out[3] = 0x80 | (cp & 0x3f); out[4] = 0;
    }
}

/* #rrggbb, o #aarrggbb como lo escribe Qt cuando tiene transparencia. */
static struct rgba parse_color(const char *value)
{
    if (value[0] != '#')
        return (struct rgba){ 0, 0, 0, 1 };
    const unsigned long v = strtoul(value + 1, NULL, 16);
    return (struct rgba){ ((v >> 16) & 0xff) / 255.0, ((v >> 8) & 0xff) / 255.0, (v & 0xff) / 255.0,
                          strlen(value + 1) == 8 ? ((v >> 24) & 0xff) / 255.0 : 1 };
}

static void set_correcting(bool on)
{
    if (on == correcting)
        return;
    correcting = on;
    field_reset();
    if (want_im() && !im) {
        blocked = false;
        retried = false;
        start_im();
    }
    update();
}

static void apply_line(char *line)
{
    char *value = strchr(line, ' ');
    if (!value)
        return;
    *value++ = 0;

    if (!strcmp(line, "width")) style.width = atof(value);
    else if (!strcmp(line, "height")) style.height = atof(value);
    else if (!strcmp(line, "icon")) style.icon = atof(value);
    else if (!strcmp(line, "below")) style.below = atof(value);
    else if (!strcmp(line, "overshoot")) style.overshoot = atof(value);
    else if (!strcmp(line, "open")) style.open_ms = atoi(value) > 0 ? atoi(value) : 1;
    else if (!strcmp(line, "close")) style.close_ms = atoi(value) > 0 ? atoi(value) : 1;
    else if (!strcmp(line, "glyph")) put_utf8(style.glyph, strtoul(value, NULL, 16));
    else if (!strcmp(line, "font")) snprintf(style.font, sizeof style.font, "%s", value);
    else if (!strcmp(line, "hide")) {
        hidden = atoi(value) != 0;
        /* Se va sin animación: la de la shell aparece en el mismo sitio. */
        if (hidden && phase != HIDDEN) {
            phase = HIDDEN;
            draw(1, 0);
            wl_surface_commit(surface);
        }
        update();
        return;
    }
    else if (!strcmp(line, "shift")) {
        int x = 0, y = 0;
        sscanf(value, "%d %d", &x, &y);
        shift_x = x > 0 ? x : 0;
        shift_y = y > 0 ? y : 0;
    }
    else if (!strcmp(line, "color") && value[0] == '#') {
        const struct rgba c = parse_color(value);
        style.r = c.r;
        style.g = c.g;
        style.b = c.b;
        style.a = c.a;
    }
    else if (!strcmp(line, "bubble-height")) bubble.height = atof(value);
    else if (!strcmp(line, "bubble-text")) bubble.text = atof(value);
    else if (!strcmp(line, "bubble-font")) snprintf(bubble.font, sizeof bubble.font, "%s", value);
    else if (!strcmp(line, "bubble-bg")) bubble.bg = parse_color(value);
    else if (!strcmp(line, "bubble-border")) bubble.border = parse_color(value);
    else if (!strcmp(line, "bubble-ink")) bubble.ink = parse_color(value);
    else if (!strcmp(line, "bubble-close")) bubble.close = parse_color(value);
    else if (!strcmp(line, "pause")) {
        paused = atoi(value) != 0;
        field_reset();
        update();
        return;
    }
    else if (!strcmp(line, "correct")) {
        set_correcting(atoi(value) != 0);
        return;
    }
#ifdef WITH_AUTOCORRECT
    else if (!strcmp(line, "forget")) ac_forget();
    else if (!strcmp(line, "learn")) ac_learn(value);
#endif
    if (phase == OPEN)
        render();
}

static void read_stdin(void)
{
    static char buf[1024];
    static size_t len;
    const ssize_t n = read(STDIN_FILENO, buf + len, sizeof buf - 1 - len);
    if (n == 0)
        exit(0);    /* la shell se cerró */
    if (n < 0)
        return;
    len += n;
    buf[len] = 0;

    char *start = buf, *nl;
    while ((nl = strchr(start, '\n'))) {
        *nl = 0;
        apply_line(start);
        start = nl + 1;
    }
    len = strlen(start);
    memmove(buf, start, len + 1);
    if (len >= sizeof buf - 1)
        len = 0;    /* una línea absurda: se tira */
}

/* ── Arranque ── */

/* El ratón sobre la burbuja: clic en la palabra la acepta; en la ×, la
 * rechaza. */
static double mouse_x, mouse_y;
static bool mouse_here;

static void mouse_enter(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *on,
                        wl_fixed_t x, wl_fixed_t y)
{
    mouse_here = surface && on == surface;
    mouse_x = wl_fixed_to_double(x);
    mouse_y = wl_fixed_to_double(y);
}
static void mouse_leave(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *on) { mouse_here = false; }
static void mouse_motion(void *d, struct wl_pointer *p, uint32_t t, wl_fixed_t x, wl_fixed_t y)
{
    mouse_x = wl_fixed_to_double(x);
    mouse_y = wl_fixed_to_double(y);
}
static void mouse_button(void *d, struct wl_pointer *p, uint32_t s, uint32_t t, uint32_t button, uint32_t state)
{
    if (!mouse_here || state != WL_POINTER_BUTTON_STATE_PRESSED || content != BUBBLE || !offer[0])
        return;
    /* Hyprland también manda los clics en la sombra: esos no cuentan. */
    if (mouse_x < box_x || mouse_y < box_y || mouse_x > box_x + box_w || mouse_y > box_y + box_h)
        return;
    if (offer_undo)
        undo_accept();
    else if (mouse_x >= box_x + box_w - close_w)
        offer_reject();
    else
        offer_accept();
}
static void mouse_axis(void *d, struct wl_pointer *p, uint32_t t, uint32_t axis, wl_fixed_t v) {}
static const struct wl_pointer_listener pointer_listener = {
    .enter = mouse_enter, .leave = mouse_leave, .motion = mouse_motion,
    .button = mouse_button, .axis = mouse_axis,
};

static void seat_capabilities(void *d, struct wl_seat *s, uint32_t can)
{
    if ((can & WL_SEAT_CAPABILITY_POINTER) && !pointer) {
        pointer = wl_seat_get_pointer(s);
        wl_pointer_add_listener(pointer, &pointer_listener, NULL);
    } else if (!(can & WL_SEAT_CAPABILITY_POINTER) && pointer) {
        wl_pointer_destroy(pointer);
        pointer = NULL;
        mouse_here = false;
    }
}
static void seat_name(void *d, struct wl_seat *s, const char *name) {}
static const struct wl_seat_listener seat_listener = { .capabilities = seat_capabilities, .name = seat_name };

static void global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t version)
{
    if (!strcmp(iface, wl_compositor_interface.name))
        compositor = wl_registry_bind(r, name, &wl_compositor_interface, version < 6 ? version : 6);
    else if (!strcmp(iface, wl_shm_interface.name))
        shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, wl_seat_interface.name) && !seat) {
        seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
        wl_seat_add_listener(seat, &seat_listener, NULL);
    }
    else if (!strcmp(iface, zwp_input_method_manager_v2_interface.name))
        im_manager = wl_registry_bind(r, name, &zwp_input_method_manager_v2_interface, 1);
}
static void global_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener registry_listener = { global, global_remove };

int main(int argc, char **argv)
{
    display = wl_display_connect(NULL);
    if (!display) {
        emit("{\"error\": \"sin conexión con Wayland\"}");
        return 1;
    }
    wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, NULL);
    wl_display_roundtrip(display);
    if (!compositor || !shm || !seat) {
        emit("{\"error\": \"al compositor le faltan wl_compositor, wl_shm o wl_seat\"}");
        return 1;
    }
    if (!im_manager)
        emit("{\"error\": \"el compositor no ofrece input-method-v2: no habrá indicador de Bloq Mayús ni autocorrección\"}");

#ifdef WITH_AUTOCORRECT
    /* La lista de palabras la pasa caps-caret.sh. */
    spelling = argc > 1 && ac_init(argv[1]);
#endif
    emit(spelling ? "{\"spelling\": true}" : "{\"spelling\": false}");

    debug_open();
    debug("arranca (autocorrección %s)", spelling ? "sí" : "no");
    fcntl(STDIN_FILENO, F_SETFL, fcntl(STDIN_FILENO, F_GETFL) | O_NONBLOCK);

    /* La luz de Bloq Mayús, cada 120 ms: es leer un archivo de sysfs. */
    const int timer = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC | TFD_NONBLOCK);
    const struct itimerspec every = { { 0, 120 * 1000000 }, { 0, 1000000 } };
    timerfd_settime(timer, 0, &every, NULL);
    rescan_leds();

    struct pollfd fds[3] = {
        { wl_display_get_fd(display), POLLIN, 0 },
        { timer, POLLIN, 0 },
        { STDIN_FILENO, POLLIN, 0 },
    };

    for (;;) {
        while (wl_display_prepare_read(display) != 0)
            wl_display_dispatch_pending(display);
        wl_display_flush(display);

        /* Animando sin ventana visible no llegan cuadros: el cierre se
         * termina a mano. */
        int timeout = phase == CLOSING ? 16 : -1;
        if (offer_at > 0) {
            const int left = (int)fmax(0, offer_at - now_ms()) + 1;
            if (timeout < 0 || left < timeout)
                timeout = left;
        }
        if (undo.offered) {
            const double at = undo.confirm_at ? undo.confirm_at : undo.until;
            const int left = (int)fmax(0, at - now_ms()) + 1;
            if (timeout < 0 || left < timeout)
                timeout = left;
        }
        if (poll(fds, 3, timeout) < 0 && errno != EINTR) {
            wl_display_cancel_read(display);
            return 1;
        }

        if (fds[0].revents & POLLIN) {
            if (wl_display_read_events(display) < 0)
                return 1;   /* Hyprland se fue */
        } else {
            wl_display_cancel_read(display);
        }
        if (fds[0].revents & (POLLERR | POLLHUP))
            return 1;
        wl_display_dispatch_pending(display);

        if (fds[1].revents & POLLIN) {
            uint64_t expirations;
            if (read(timer, &expirations, sizeof expirations) > 0)
                poll_caps();
        }
        if (fds[2].revents & (POLLIN | POLLHUP))
            read_stdin();

        if (phase == CLOSING && now_ms() - phase_start > style.close_ms + 50)
            render();
        if (offer_at > 0 && now_ms() >= offer_at)
            offer_due();
        if (undo.offered && now_ms() >= (undo.confirm_at ? undo.confirm_at : undo.until))
            undo_due();
    }
}
