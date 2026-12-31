/* boost-hold: retiene un momento el perfil "performance" de
 * power-profiles-daemon, y lo suelta solo. Es la mano del impulso al
 * interactuar (domain/power/Boost.qml); lo arranca y le habla
 * data/power/BoostRepository.qml, por un socket.
 *
 * Por qué un programa aparte, y en C: retener (HoldProfile) es la forma
 * limpia de pedir potencia prestada. No toca el perfil que elegiste, no
 * escribe en disco y, si quien retiene desaparece, el demonio la suelta
 * solo. Pero la retención vive lo que viva la conexión de D-Bus de quien
 * la pidió: un `busctl call` suelto la perdería al salir, y QML no puede
 * hacer llamadas de D-Bus. Hace falta un proceso que se quede. En C con
 * sd-bus (libsystemd, que ya está en cualquier Arch) son 27 KB y 3 MB de
 * memoria; en Python serían 30 MB.
 *
 * Las órdenes llegan por un socket (su ruta es el primer argumento) y, si
 * no, por la entrada estándar. Por qué las dos: lo que la shell escribe en la
 * entrada estándar de un proceso no sale hasta que QML vuelve a su bucle de
 * eventos, y abrir una ventana pesada (Ajustes) lo tiene ocupado medio
 * segundo: la orden llegaba cuando ya no hacía falta (medido: hasta 576 ms).
 * Por el socket la shell puede vaciar el envío en el acto (Socket.flush()).
 * La entrada estándar se queda para lo que no falla nunca: si se cierra, es
 * que la shell ya no está, y esto suelta y termina.
 *
 * Órdenes (una por línea):
 *   hold <ms> <máx m°C> <enviado>   retener <ms> desde ahora. Si ya retiene,
 *                                   solo alarga el plazo (sin tocar D-Bus).
 *                                   <enviado> es Date.now() de la shell: sirve
 *                                   para medir cuánto tardó la orden en llegar.
 *   release                         soltar ya. Siempre contesta.
 *   active                          ¿qué perfil está activo? Contesta
 *                                   {"active": "balanced", "held": false}
 *                                   (held: si es por una retención de aquí).
 *                                   Es una lectura barata, para que la shell
 *                                   se entere de un cambio hecho por fuera.
 * Respuestas (una línea JSON; solo cuando algo CAMBIA, no por cada orden):
 *   {"ready": true, "socket": true} socket: si pudo abrir el suyo
 *   {"unavailable": "daemon"}       no hay power-profiles-daemon corriendo
 *   {"unavailable": "sensor"}       no hay lectura de temperatura: sin guarda
 *                                   no hay impulso. En los dos casos termina.
 *   {"held": true, "ms": 9.7, "lag": 0.4, "temp": 41, "turbo": true}
 *        ms: lo que tardó el demonio; lag: lo que tardó la orden en llegar;
 *        turbo: si el procesador tiene el turbo encendido (sin él, el
 *        impulso rinde menos)
 *   {"held": false, "why": "deadline", "heldMs": 580, "temp": 43}
 *        why: deadline (venció el plazo), release (lo pidió la shell),
 *             external (alguien eligió otro perfil), cap (tope de tiempo
 *             seguido), hot (se calentó), daemon (el demonio se reinició)
 *   {"denied": "hot", "temp": 71}   no se retuvo: hot, profile (el perfil
 *   {"denied": "profile", "active": "power-saver"}   activo no es balanced),
 *   {"denied": "rest"}              rest (descanso tras el tope) o
 *   {"denied": "daemon"}            daemon (no contestó cuál es el activo)
 *   {"error": "…"}                  el demonio no quiso, o no contestó
 *
 * La temperatura: no arranca con el procesador en el máximo que diga la
 * shell (70 °C) o más, ni si no se puede leer. Una retención en curso se
 * mira cada segundo y se corta ABORT_EXTRA más arriba (80 °C): el margen
 * evita que una que arrancó a 69 °C se corte por su propio calor al instante.
 *
 * Cuatro seguros para que el equipo nunca se quede en "performance":
 *   1. El plazo lo vigila ESTE programa, con el reloj que sigue contando
 *      mientras el equipo duerme: una shell colgada no lo alarga.
 *   2. Tope de CAP_MS retenidos por tanda, pida lo que pida la shell, y un
 *      descanso de REST_MS. Una tanda son las retenciones que se encadenan
 *      sin ese descanso entre una y otra: soltar y volver a pedir al
 *      instante no pone el tope en cero.
 *   3. Si la shell muere se cierra la entrada estándar y esto suelta y sale;
 *      y si esto muere, el demonio suelta solo.
 *   4. Si el demonio no contesta a tiempo al pedir o al soltar, no se sabe
 *      si quedó retenido: esto termina, y al cerrarse su conexión el demonio
 *      suelta lo que hubiera. La shell lo vuelve a arrancar.
 *
 * Nunca despierta al demonio si está parado (auto_start apagado): en un
 * equipo que usa TLP o auto-cpufreq no hay que arrancárselo por detrás.
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>
#include <systemd/sd-bus.h>

#define REASON "Impulso al interactuar con la shell"
#define APP_ID "quickshell"

#define CAP_MS 3000        /* lo más que retiene por tanda */
#define REST_MS 1000       /* descanso después del tope; menos no corta la tanda */
#define MAX_HOLD_MS 2000   /* lo más que alarga una sola orden */
#define ABORT_EXTRA 10000  /* m°C sobre el máximo para soltar a media retención */
#define TEMP_EVERY_MS 1000 /* con una retención en curso, releer la temperatura así */
#define CALL_TIMEOUT_USEC (2 * 1000 * 1000)

struct api { const char *name, *path, *iface; };
/* El nombre nuevo (0.20+) y el de siempre: se usa el que conteste. */
static const struct api APIS[] = {
    { "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles" },
    { "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles" },
};

static sd_bus *bus;
static int api;
static int held;
static uint32_t cookie;
static int64_t deadline, held_since, rest_until, temp_read_at;
static int64_t streak_ms;    /* lo retenido en esta tanda, sin la retención en curso */
static int64_t dropped_at;   /* cuándo terminó la última retención */
static long max_temp;
static char sensor[300];

/* Milisegundos del reloj que NO se detiene al suspender. */
static int64_t now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_BOOTTIME, &t);
    return (int64_t) t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

static double precise_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000.0 + t.tv_nsec / 1e6;
}

static void say(const char *format, ...) {
    va_list args;
    va_start(args, format);
    vprintf(format, args);
    va_end(args);
    putchar('\n');
    if (fflush(stdout) != 0)
        exit(0);   /* nadie escucha: la shell ya no está */
}

/* Copia `text` a `out` sin nada que rompa una cadena JSON (comillas, barras
 * invertidas, saltos de línea): los mensajes de error los escribe otro. */
static const char *plain(char *out, size_t size, const char *text) {
    size_t i = 0;
    for (; text[i] && i + 1 < size; i++) {
        unsigned char c = (unsigned char) text[i];
        out[i] = (c == '"' || c == '\\') ? '\'' : c < 0x20 ? ' ' : (char) c;
    }
    out[i] = '\0';
    return out;
}

/* ── la temperatura ─────────────────────────────────────────────────── */

static int read_line(const char *path, char *out, size_t size) {
    FILE *f = fopen(path, "r");
    if (!f)
        return -1;
    char *ok = fgets(out, (int) size, f);
    fclose(f);
    if (!ok)
        return -1;
    out[strcspn(out, "\n")] = '\0';
    return 0;
}

/* El sensor del encapsulado del procesador. Se busca por su nombre y no por
 * su número (thermal_zone1 hoy, otro mañana): x86_pkg_temp en Intel; en AMD,
 * k10temp por hwmon. */
static void find_sensor(void) {
    char path[300], value[64];
    DIR *dir = opendir("/sys/class/thermal");
    struct dirent *entry;
    while (dir && (entry = readdir(dir))) {
        if (strncmp(entry->d_name, "thermal_zone", 12) != 0)
            continue;
        snprintf(path, sizeof path, "/sys/class/thermal/%s/type", entry->d_name);
        if (read_line(path, value, sizeof value) == 0 && strcmp(value, "x86_pkg_temp") == 0) {
            snprintf(sensor, sizeof sensor, "/sys/class/thermal/%s/temp", entry->d_name);
            break;
        }
    }
    if (dir)
        closedir(dir);
    if (sensor[0])
        return;

    dir = opendir("/sys/class/hwmon");
    while (dir && (entry = readdir(dir))) {
        if (strncmp(entry->d_name, "hwmon", 5) != 0)
            continue;
        snprintf(path, sizeof path, "/sys/class/hwmon/%s/name", entry->d_name);
        if (read_line(path, value, sizeof value) == 0
            && (strcmp(value, "coretemp") == 0 || strcmp(value, "k10temp") == 0)) {
            snprintf(sensor, sizeof sensor, "/sys/class/hwmon/%s/temp1_input", entry->d_name);
            break;
        }
    }
    if (dir)
        closedir(dir);
}

/* ¿El turbo está encendido? Solo se sabe con intel_pstate; si no, se dice que sí. */
static int turbo_on(void) {
    char value[16];
    if (read_line("/sys/devices/system/cpu/intel_pstate/no_turbo", value, sizeof value) != 0)
        return 1;
    return value[0] != '1';
}

/* En m°C, o -1 si no se pudo leer. */
static long read_temp(void) {
    char value[64];
    temp_read_at = now_ms();
    if (!sensor[0] || read_line(sensor, value, sizeof value) != 0)
        return -1;
    return strtol(value, NULL, 10);
}

/* ── D-Bus ──────────────────────────────────────────────────────────── */

/* Una llamada al demonio SIN despertarlo si está parado. */
static int call(const char *iface, const char *member, sd_bus_error *error,
                sd_bus_message **reply, const char *types, ...) {
    sd_bus_message *message = NULL;
    int r = sd_bus_message_new_method_call(bus, &message, APIS[api].name, APIS[api].path, iface, member);
    if (r < 0)
        return r;
    sd_bus_message_set_auto_start(message, 0);
    if (types && *types) {
        va_list args;
        va_start(args, types);
        r = sd_bus_message_appendv(message, types, args);
        va_end(args);
    }
    if (r >= 0)
        r = sd_bus_call(bus, message, CALL_TIMEOUT_USEC, error, reply);
    sd_bus_message_unref(message);
    return r;
}

/* El perfil activo ahora mismo; devuelve 0 y lo copia, o un error. */
static int active_profile(char *out, size_t size, sd_bus_error *error) {
    sd_bus_message *reply = NULL;
    const char *value = NULL;
    int r = call("org.freedesktop.DBus.Properties", "Get", error, &reply, "ss", APIS[api].iface, "ActiveProfile");
    if (r >= 0)
        r = sd_bus_message_read(reply, "v", "s", &value);
    if (r >= 0 && value)
        snprintf(out, size, "%s", value);
    sd_bus_message_unref(reply);
    return r;
}

/* ¿El demonio contestó con un "no" claro? Entonces seguro que no retuvo. */
static int refused(const sd_bus_error *error) {
    static const char *const CLEAR[] = {
        SD_BUS_ERROR_ACCESS_DENIED, SD_BUS_ERROR_INVALID_ARGS, SD_BUS_ERROR_FAILED,
        SD_BUS_ERROR_SERVICE_UNKNOWN, SD_BUS_ERROR_NAME_HAS_NO_OWNER,
        SD_BUS_ERROR_UNKNOWN_METHOD, SD_BUS_ERROR_UNKNOWN_OBJECT, SD_BUS_ERROR_UNKNOWN_INTERFACE,
    };
    for (size_t i = 0; i < sizeof CLEAR / sizeof *CLEAR; i++)
        if (sd_bus_error_has_name(error, CLEAR[i]))
            return 1;
    return 0;
}

static void drop(const char *why) {
    if (!held)
        return;
    held = 0;
    dropped_at = now_ms();
    streak_ms += dropped_at - held_since;
    say("{\"held\": false, \"why\": \"%s\", \"heldMs\": %lld, \"temp\": %ld}",
        why, (long long) (dropped_at - held_since), read_temp() / 1000);
}

static void release(const char *why) {
    if (held) {
        sd_bus_error error = SD_BUS_ERROR_NULL;
        /* Si ya no existe (cambiaron el perfil a mano), el error no importa. */
        int r = call(APIS[api].iface, "ReleaseProfile", &error, NULL, "u", cookie);
        sd_bus_error_free(&error);
        drop(why);
        /* No contestó: no se sabe si soltó. Al cerrarse la conexión, seguro. */
        if (r == -ETIMEDOUT)
            exit(1);
    } else if (strcmp(why, "release") == 0) {
        /* La shell espera este acuse antes de cambiar el perfil a mano. */
        say("{\"held\": false, \"why\": \"release\", \"heldMs\": 0, \"temp\": %ld}", read_temp() / 1000);
    }
}

/* Con una retención en curso: ¿se calentó? Se mira como mucho cada
 * TEMP_EVERY_MS. Sin lectura no hay guarda, así que también se suelta. */
static void watch_heat(int64_t now) {
    if (!held || now - temp_read_at < TEMP_EVERY_MS)
        return;
    long temp = read_temp();
    if (temp < 0 || temp >= max_temp + ABORT_EXTRA)
        release("hot");
}

static void hold(long ms, long max, double sent) {
    int64_t now = now_ms();

    if (ms < 50)
        ms = 50;
    if (ms > MAX_HOLD_MS)
        ms = MAX_HOLD_MS;

    /* Ya retiene: solo se alarga. Y de paso se mira que no se haya calentado. */
    if (held) {
        if (now + ms > deadline)
            deadline = now + ms;
        watch_heat(now);
        return;
    }

    /* ¿Sigue la tanda anterior, o ya descansó? Si le queda casi nada del
     * tope, no vale la pena arrancar: que descanse primero. */
    if (now - dropped_at >= REST_MS)
        streak_ms = 0;
    else if (streak_ms > CAP_MS - 100 && rest_until < dropped_at + REST_MS)
        rest_until = dropped_at + REST_MS;

    if (now < rest_until) {
        say("{\"denied\": \"rest\"}");
        return;
    }

    long temp = read_temp();
    if (temp < 0 || temp >= max) {
        say("{\"denied\": \"hot\", \"temp\": %ld}", temp / 1000);
        return;
    }

    /* Solo sobre "balanced". En bajo consumo la retención se impondría igual
     * (el demonio no lo impide), y en alto rendimiento no hay nada que pedir. */
    sd_bus_error error = SD_BUS_ERROR_NULL;
    char active[64] = "";
    if (active_profile(active, sizeof active, &error) < 0) {
        say("{\"denied\": \"daemon\"}");
        sd_bus_error_free(&error);
        return;
    }
    if (strcmp(active, "balanced") != 0) {
        say("{\"denied\": \"profile\", \"active\": \"%s\"}", active);
        return;
    }

    sd_bus_message *reply = NULL;
    double start = precise_ms();
    int called = call(APIS[api].iface, "HoldProfile", &error, &reply, "sss", "performance", REASON, APP_ID);
    int r = called;
    if (r >= 0)
        r = sd_bus_message_read(reply, "u", &cookie);
    sd_bus_message_unref(reply);
    if (r < 0) {
        char text[200];
        say("{\"error\": \"HoldProfile: %s\"}",
            plain(text, sizeof text, error.message ? error.message : strerror(-r)));
        /* Si el demonio dijo que no, no hay nada retenido. Pero si no
         * contestó a tiempo (o contestó algo que no se entiende), la
         * petición sigue en su cola y la puede conceder después, con un
         * número que aquí nadie conoce: nadie la soltaría. Terminar cierra
         * la conexión, y con ella el demonio suelta lo que haya concedido. */
        int clear = called < 0 && refused(&error);
        sd_bus_error_free(&error);
        if (!clear)
            exit(1);
        return;
    }

    struct timespec wall;
    clock_gettime(CLOCK_REALTIME, &wall);
    double lag = sent > 0 ? wall.tv_sec * 1000.0 + wall.tv_nsec / 1e6 - sent : 0;

    held = 1;
    max_temp = max;
    held_since = now_ms();
    deadline = held_since + ms;
    say("{\"held\": true, \"ms\": %.1f, \"lag\": %.1f, \"temp\": %ld, \"turbo\": %s}",
        precise_ms() - start, lag < 0 ? 0 : lag, temp / 1000, turbo_on() ? "true" : "false");
}

/* El demonio avisa cuando suelta una retención porque alguien eligió otro perfil. */
static int on_released(sd_bus_message *message, void *data, sd_bus_error *error) {
    uint32_t which = 0;
    (void) data; (void) error;
    if (sd_bus_message_read(message, "u", &which) >= 0 && held && which == cookie)
        drop("external");
    return 0;
}

/* El demonio se fue (se reinició, lo pararon): la retención murió con él. */
static int on_owner(sd_bus_message *message, void *data, sd_bus_error *error) {
    const char *name, *before, *after;
    (void) data; (void) error;
    if (sd_bus_message_read(message, "sss", &name, &before, &after) >= 0 && after && !*after)
        drop("daemon");
    return 0;
}

static void command(char *line) {
    long ms = 0, max = 0;
    double sent = 0;
    if (sscanf(line, "hold %ld %ld %lf", &ms, &max, &sent) >= 2)
        hold(ms, max, sent);
    else if (strcmp(line, "release") == 0)
        release("release");
    else if (strcmp(line, "active") == 0) {
        sd_bus_error error = SD_BUS_ERROR_NULL;
        char active[64] = "";
        if (active_profile(active, sizeof active, &error) >= 0)
            say("{\"active\": \"%s\", \"held\": %s}", active, held ? "true" : "false");
        sd_bus_error_free(&error);
    }
}

/* ── las órdenes ────────────────────────────────────────────────────── */

struct input { char buffer[256]; size_t used; };

/* Lee lo que haya en `fd` y ejecuta las líneas completas. Devuelve 0 si el
 * otro lado cerró. */
static int feed(struct input *in, int fd) {
    ssize_t n = read(fd, in->buffer + in->used, sizeof in->buffer - 1 - in->used);
    if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR))
        return 0;
    if (n < 0)
        return 1;

    in->used += (size_t) n;
    in->buffer[in->used] = '\0';
    char *start = in->buffer, *end;
    while ((end = strchr(start, '\n'))) {
        *end = '\0';
        command(start);
        start = end + 1;
    }
    in->used = strlen(start);
    memmove(in->buffer, start, in->used + 1);
    if (in->used >= sizeof in->buffer - 1)
        in->used = 0;          /* una línea absurda: se descarta */
    return 1;
}

static const char *socket_path;

static void forget_socket(void) {
    if (socket_path)
        unlink(socket_path);
}

/* Cuando la shell lo apaga (SIGTERM) no pasa por atexit: se limpia aquí. La
 * retención, si la hay, la suelta el demonio al cerrarse la conexión. */
static void on_signal(int number) {
    (void) number;
    if (socket_path)
        unlink(socket_path);
    _exit(0);
}

/* El socket donde la shell manda las órdenes. -1 si no se pudo: entonces
 * solo queda la entrada estándar, que es más lenta pero funciona. */
static int open_socket(const char *path) {
    struct sockaddr_un address = { .sun_family = AF_UNIX };
    if (!path || strlen(path) >= sizeof address.sun_path)
        return -1;
    strcpy(address.sun_path, path);

    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0)
        return -1;

    unlink(path);                 /* el de una shell anterior */
    mode_t before = umask(077);   /* solo tú */
    int r = bind(fd, (struct sockaddr *) &address, sizeof address);
    umask(before);
    if (r < 0 || listen(fd, 1) < 0) {
        close(fd);
        return -1;
    }

    socket_path = path;
    atexit(forget_socket);
    return fd;
}

int main(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);
    signal(SIGHUP, on_signal);

    if (sd_bus_default_system(&bus) < 0) {
        say("{\"unavailable\": \"daemon\"}");
        return 0;
    }

    /* ¿Con qué nombre contesta? Si el bus dice que con ninguno, no hay
     * demonio corriendo. Pero si alguno no contestó a tiempo (el demonio
     * existe y está atascado), no se puede decir que no lo hay: se sale con
     * error, sin mensaje, y la shell vuelve a intentarlo. */
    int found = 0, unsure = 0;
    for (api = 0; api < (int) (sizeof APIS / sizeof *APIS) && !found; api++) {
        sd_bus_error error = SD_BUS_ERROR_NULL;
        char active[64];
        found = active_profile(active, sizeof active, &error) >= 0;
        if (!found && !refused(&error))
            unsure = 1;
        sd_bus_error_free(&error);
        if (found)
            break;
    }
    if (!found && unsure)
        return 1;
    if (!found) {
        say("{\"unavailable\": \"daemon\"}");
        return 0;
    }

    char match[300];
    sd_bus_match_signal(bus, NULL, NULL, APIS[api].path, APIS[api].iface, "ProfileReleased", on_released, NULL);
    snprintf(match, sizeof match,
             "type='signal',sender='org.freedesktop.DBus',interface='org.freedesktop.DBus',"
             "member='NameOwnerChanged',arg0='%s'", APIS[api].name);
    sd_bus_add_match(bus, NULL, match, on_owner, NULL);

    /* Sin lectura de temperatura no hay guarda: no hay impulso. */
    find_sensor();
    if (read_temp() < 0) {
        say("{\"unavailable\": \"sensor\"}");
        return 0;
    }

    int listener = open_socket(argc > 1 ? argv[1] : NULL);
    int client = -1;
    struct input from_stdin = { .used = 0 }, from_client = { .used = 0 };

    say("{\"ready\": true, \"socket\": %s}", listener >= 0 ? "true" : "false");

    for (;;) {
        int r;
        while ((r = sd_bus_process(bus, NULL)) > 0)
            ;
        if (r < 0)
            return 1;   /* se cayó el bus: la shell nos vuelve a arrancar */

        int64_t now = now_ms();
        if (held && streak_ms + (now - held_since) >= CAP_MS) {
            rest_until = now + REST_MS;
            release("cap");
        } else if (held && now >= deadline) {
            release("deadline");
        } else {
            watch_heat(now);
        }

        /* Dormir hasta lo primero: una orden, un aviso del bus, el plazo, el
         * tope o la hora de mirar la temperatura. */
        int timeout = -1;
        if (held) {
            int64_t until = deadline;
            if (held_since + CAP_MS - streak_ms < until)
                until = held_since + CAP_MS - streak_ms;
            if (temp_read_at + TEMP_EVERY_MS < until)
                until = temp_read_at + TEMP_EVERY_MS;
            timeout = until > now ? (int) (until - now) : 0;
        }
        uint64_t bus_until = 0;
        if (sd_bus_get_timeout(bus, &bus_until) >= 0 && bus_until != UINT64_MAX) {
            struct timespec t;
            clock_gettime(CLOCK_MONOTONIC, &t);
            uint64_t monotonic = (uint64_t) t.tv_sec * 1000000 + (uint64_t) t.tv_nsec / 1000;
            int wait = bus_until > monotonic ? (int) ((bus_until - monotonic) / 1000) + 1 : 0;
            if (timeout < 0 || wait < timeout)
                timeout = wait;
        }

        /* Un fd negativo, poll lo ignora: así el arreglo es siempre el mismo. */
        struct pollfd fds[4] = {
            { .fd = STDIN_FILENO, .events = POLLIN },
            { .fd = sd_bus_get_fd(bus), .events = (short) sd_bus_get_events(bus) },
            { .fd = listener, .events = POLLIN },
            { .fd = client, .events = POLLIN },
        };
        if (poll(fds, 4, timeout) < 0) {
            if (errno == EINTR)
                continue;
            return 1;
        }

        /* La shell cerró la entrada estándar: ya no está. Soltar y salir. */
        if ((fds[0].revents & (POLLIN | POLLHUP | POLLERR)) && !feed(&from_stdin, STDIN_FILENO)) {
            release("release");
            return 0;
        }

        /* Órdenes por el socket. Si se corta, se espera a que vuelva a conectar. */
        if (client >= 0 && (fds[3].revents & (POLLIN | POLLHUP | POLLERR)) && !feed(&from_client, client)) {
            close(client);
            client = -1;
            from_client.used = 0;
        }

        /* Una shell a la vez: la conexión nueva reemplaza a la anterior. */
        if (listener >= 0 && (fds[2].revents & POLLIN)) {
            int fd = accept4(listener, NULL, NULL, SOCK_CLOEXEC | SOCK_NONBLOCK);
            if (fd >= 0) {
                if (client >= 0)
                    close(client);
                client = fd;
                from_client.used = 0;
            }
        }
    }
}
