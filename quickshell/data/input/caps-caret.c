/*
 * caps-caret: Bloq Mayús y la pastilla ⇪ debajo del cursor de TEXTO.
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
 * Solo hay un método de entrada a la vez. Para no quitarle el lugar a
 * fcitx5 o ibus, este se registra SOLO mientras Bloq Mayús está encendido; y
 * si ya hay otro, Hyprland contesta `unavailable` y este se hace a un lado
 * (y no hay pastilla). Nunca captura el teclado:
 * lo que escribes le llega a la app igual que sin él.
 *
 * Mensajes de salida (stdout, una línea JSON cada uno)
 * ----------------------------------------------------
 *     {"caps": true}       cambió Bloq Mayús
 *     {"caret": true}      la pastilla está debajo del cursor de texto
 *     {"caret": false}     ya no (Bloq Mayús apagado, o la app no tiene un
 *                          campo de texto activo o no dice dónde está)
 *     {"error": "…"}       algo no deja enseñarla (otro método de entrada)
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
 * Si stdin se cierra (la shell se fue), el programa termina.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <math.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>

#include <cairo.h>
#include <pango/pangocairo.h>
#include <wayland-client.h>

#include "input-method-unstable-v2-client-protocol.h"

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
 * una línea y casi sin ancho. Code (Chromium) manda siempre un cuadro de
 * 500×500 que no dice nada de dónde está el cursor; con eso la pastilla
 * salía junto a la ventana. Un cursor nunca mide eso, ni con el texto muy
 * grande: más de CARET_MAX px se trata como "no se sabe dónde está". */
#define CARET_MAX 200
static bool caret_known(void)
{
    return rect_h > 0 && rect_h <= CARET_MAX && rect_w <= CARET_MAX;
}

static bool caps;
static bool blocked;    /* otro método de entrada tiene el lugar */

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

static int logical_w(void) { return (int)ceil(style.width * ROOM) + 2 + shift_x; }
static int logical_h(void) { return (int)ceil(style.below + style.height * ROOM) + 2 + shift_y; }

static void buffer_release(void *data, struct wl_buffer *buffer)
{
    wl_buffer_destroy(buffer);
}
static const struct wl_buffer_listener buffer_listener = { buffer_release };

static void frame_done(void *data, struct wl_callback *cb, uint32_t time);
static const struct wl_callback_listener frame_listener = { frame_done };

static void draw(double scale, double opacity)
{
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
    double x0 = (rect_x > 0 ? rect_x : 0) + shift_x;
    if (x0 > lw - style.width)
        x0 = lw - style.width;
    const double y0 = above ? lh - style.below - style.height : style.below + shift_y;
    const double ox = x0, oy = above ? y0 + style.height : y0;

    cairo_push_group(cr);
    cairo_translate(cr, ox, oy);
    cairo_scale(cr, scale, scale);
    cairo_translate(cr, -ox, -oy);

    /* La pastilla: redonda en los dos lados. */
    const double radius = style.height / 2;
    cairo_new_sub_path(cr);
    cairo_arc(cr, x0 + style.width - radius, y0 + radius, radius, -M_PI / 2, M_PI / 2);
    cairo_arc(cr, x0 + radius, y0 + radius, radius, M_PI / 2, 3 * M_PI / 2);
    cairo_close_path(cr);
    cairo_set_source_rgba(cr, style.r, style.g, style.b, style.a);
    cairo_fill(cr);

    /* El glifo, centrado por su tinta (como Icon con centerInk). */
    PangoLayout *layout = pango_cairo_create_layout(cr);
    PangoFontDescription *font = pango_font_description_from_string(style.font);
    pango_font_description_set_family(font, style.font);
    pango_font_description_set_absolute_size(font, style.icon * PANGO_SCALE);
    pango_layout_set_font_description(layout, font);
    pango_layout_set_text(layout, style.glyph, -1);
    PangoRectangle ink;
    pango_layout_get_pixel_extents(layout, &ink, NULL);
    cairo_move_to(cr, x0 + (style.width - ink.width) / 2.0 - ink.x,
                  y0 + (style.height - ink.height) / 2.0 - ink.y);
    cairo_set_source_rgba(cr, 1, 1, 1, 1);
    pango_cairo_show_layout(cr, layout);
    pango_font_description_free(font);
    g_object_unref(layout);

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
            /* Ya no se ve: soltar el lugar de método de entrada. */
            phase = HIDDEN;
            stop_im();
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

/* ¿Se debe ver? Con Bloq Mayús, con un campo de texto activo y sabiendo
 * dónde está su cursor. */
static void update(void)
{
    const bool want = caps && active && caret_known() && !hidden;
    say_caret(want);

    /* Hyprland solo dice dónde está el cursor (text_input_rectangle) cuando
     * la emergente ya tiene algo dibujado: es al colocarla que lo calcula.
     * Mientras no se sabe, se enseña vacía (transparente, y sin recibir el
     * ratón): no se ve, pero así llega el rectángulo. */
    if (caps && active && !caret_known() && surface && phase == HIDDEN) {
        draw(1, 0);
        wl_surface_commit(surface);
    }

    if (want && (phase == HIDDEN || phase == CLOSING)) {
        phase = OPENING;
        phase_start = now_ms();
        render();
    } else if (!want && phase != HIDDEN) {
        if (!caps) {
            /* Se apagó Bloq Mayús: se va con su animación. */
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
        render();   /* el cursor se movió o cambió el aspecto */
    }

    /* Bloq Mayús apagado y nada que animar: soltar el lugar de método de
     * entrada ya (si se estaba viendo, lo suelta el final del cierre). */
    if (!caps && phase == HIDDEN && im)
        stop_im();
}

/* ── El método de entrada ── */

static void im_activate(void *d, struct zwp_input_method_v2 *m) { active_pending = true; }
static void im_deactivate(void *d, struct zwp_input_method_v2 *m) { active_pending = false; }
static void im_surrounding(void *d, struct zwp_input_method_v2 *m, const char *t, uint32_t c, uint32_t a) {}
static void im_cause(void *d, struct zwp_input_method_v2 *m, uint32_t cause) {}
static void im_content(void *d, struct zwp_input_method_v2 *m, uint32_t hint, uint32_t purpose) {}

static void im_done(void *d, struct zwp_input_method_v2 *m)
{
    if (active_pending != active) {
        active = active_pending;
        if (!active)
            rect_h = 0;     /* el siguiente campo dirá dónde está */
        update();
    }
}

static void im_unavailable(void *d, struct zwp_input_method_v2 *m)
{
    /* Ya hay otro método de entrada (fcitx5, ibus…): ese se queda. */
    emit("{\"error\": \"ya hay otro método de entrada (fcitx5, ibus): no habrá pastilla\"}");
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
    if (x == rect_x && y == rect_y && w == rect_w && h == rect_h)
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
 * momento. Se reintenta una sola vez por cada vez que se enciende Bloq Mayús. */
static int retry_ticks;
static bool retried;

static void start_im(void)
{
    if (im || blocked || !im_manager)
        return;
    retry_ticks = retried ? 0 : 2;
    im = zwp_input_method_manager_v2_get_input_method(im_manager, seat);
    zwp_input_method_v2_add_listener(im, &im_listener, NULL);

    surface = wl_compositor_create_surface(compositor);
    wl_surface_add_listener(surface, &surface_listener, NULL);
    /* La pastilla no recibe el ratón: un clic pasa a la app de abajo. */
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

    if (retry_ticks > 0 && --retry_ticks == 0 && im && !active && caps) {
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
        start_im();
    }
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
        /* #rrggbb, o #aarrggbb como lo escribe Qt cuando tiene transparencia. */
        const unsigned long v = strtoul(value + 1, NULL, 16);
        const size_t n = strlen(value + 1);
        style.a = n == 8 ? ((v >> 24) & 0xff) / 255.0 : 1;
        style.r = ((v >> 16) & 0xff) / 255.0;
        style.g = ((v >> 8) & 0xff) / 255.0;
        style.b = (v & 0xff) / 255.0;
    }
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

static void global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t version)
{
    if (!strcmp(iface, wl_compositor_interface.name))
        compositor = wl_registry_bind(r, name, &wl_compositor_interface, version < 6 ? version : 6);
    else if (!strcmp(iface, wl_shm_interface.name))
        shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, wl_seat_interface.name) && !seat)
        seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
    else if (!strcmp(iface, zwp_input_method_manager_v2_interface.name))
        im_manager = wl_registry_bind(r, name, &zwp_input_method_manager_v2_interface, 1);
}
static void global_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener registry_listener = { global, global_remove };

int main(void)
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
        emit("{\"error\": \"el compositor no ofrece input-method-v2: no habrá pastilla\"}");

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
        const int timeout = phase == CLOSING ? 16 : -1;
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
    }
}
