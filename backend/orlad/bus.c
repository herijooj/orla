// Single-reader Linux backend. All calls are on orlad's poll thread.
#include <systemd/sd-bus.h>
#include <sys/epoll.h>
#include <sys/stat.h>
#include <time.h>
#include <math.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

#define SYSTEMD "org.freedesktop.systemd1"
#define MANAGER "/org/freedesktop/systemd1"
#define PROPS "org.freedesktop.DBus.Properties"
#define MAKO "org.freedesktop.Notifications"
#define MODES "/fr/emersion/Mako"
#define LOGIN "org.freedesktop.login1"
#define POWER "org.freedesktop.UPower.PowerProfiles"
#define PROFILE "/org/freedesktop/UPower/PowerProfiles"

static sd_bus *user, *sysbus;
static int queue = -1, dirty, lost;
static struct unit {
    const char *setting;
    sd_bus **bus;
    char *path;
} units[] = {{"ORLAD_NIGHT_UNIT", &user, NULL}, {"ORLAD_HEX_UNIT", &user, NULL},
             {"ORLAD_RKVM_UNIT", &sysbus, NULL}};

static int enabled(const char *name) {
    const char *value = getenv(name);
    return value && *value;
}

static int changed(sd_bus_message *m, void *data, sd_bus_error *error) {
    if (!dirty) dirty = 1;
    return 0;
}

static int resume_signal(sd_bus_message *m, void *data, sd_bus_error *error) {
    int sleeping;
    if (sd_bus_message_read(m, "b", &sleeping) > 0 && !sleeping) dirty = 2;
    return 0;
}

static int connect_bus(sd_bus **b) {
    if (*b) return 0;
    int r = b == &user ? sd_bus_open_user(b) : sd_bus_open_system(b);
    if (r < 0 || sd_bus_set_method_call_timeout(*b, 400000) < 0) return -1;
    // Complete authentication before relying on readable events alone.
    const char *name;
    if (sd_bus_get_unique_name(*b, &name) < 0) return -1;
    struct epoll_event e = {.events = EPOLLIN};
    return epoll_ctl(queue, EPOLL_CTL_ADD, sd_bus_get_fd(*b), &e);
}

// On service replacement drop subscriptions/claims. The parent can retry
// against the new owner, rather than silently keeping a stale snapshot.
static int owner_changed(sd_bus_message *m, void *data, sd_bus_error *error) {
    lost = 1;
    return 0;
}

static int watch_owner(sd_bus *bus, const char *name) {
    char match[256];
    snprintf(match, sizeof(match), "type='signal',sender='org.freedesktop.DBus',"
        "interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='%s'", name);
    return sd_bus_add_match(bus, NULL, match, owner_changed, NULL);
}

static int properties(sd_bus **b, const char *name, const char *path) {
    if (connect_bus(b) < 0) return -1;
    return sd_bus_match_signal(*b, NULL, name, path, PROPS, "PropertiesChanged", changed, NULL);
}

void orla_close(void) {
    if (queue >= 0) close(queue);
    queue = -1;
    lost = 0;
    user = sd_bus_close_unref(user);
    sysbus = sd_bus_close_unref(sysbus);
    for (size_t i = 0; i < 3; ++i) {
        free(units[i].path);
        units[i].path = NULL;
    }
}

// -1 disabled, -2 failed (use the configured legacy fallback).
int orla_open(void) {
    int subscribed_user = 0, subscribed_system = 0;
    if (queue >= 0) return queue;
    if (!enabled("ORLAD_BUS")) return -1;
    queue = epoll_create1(EPOLL_CLOEXEC);
    if (queue < 0) goto fail;
    for (size_t i = 0; i < 3; ++i) {
        struct unit *u = &units[i];
        if (!enabled(u->setting)) continue;
        if (sd_bus_path_encode(MANAGER "/unit", getenv(u->setting), &u->path) < 0 ||
            properties(u->bus, SYSTEMD, u->path) < 0) goto fail;
        int *subscribed = u->bus == &user ? &subscribed_user : &subscribed_system;
        if (!*subscribed && sd_bus_call_method(*u->bus, SYSTEMD, MANAGER,
                SYSTEMD ".Manager", "Subscribe", NULL, NULL, "") < 0) goto fail;
        *subscribed = 1;
    }
    if (enabled("ORLAD_MAKO") && (properties(&user, MAKO, MODES) < 0 || watch_owner(user, MAKO) < 0)) goto fail;
    if (enabled("ORLAD_POWER_PROFILES") && (properties(&sysbus, POWER, PROFILE) < 0 || watch_owner(sysbus, POWER) < 0)) goto fail;
    if (enabled("ORLAD_RESUME") && (connect_bus(&sysbus) < 0 ||
        sd_bus_match_signal(sysbus, NULL, LOGIN, "/org/freedesktop/login1",
            LOGIN ".Manager", "PrepareForSleep", resume_signal, NULL) < 0)) goto fail;
    dirty = 0;
    return queue;
fail:
    orla_close();
    return -2;
}

int orla_drain(void) {
    if (queue < 0) return 0;
    struct epoll_event events[2];
    if (epoll_wait(queue, events, 2, 0) < 0) return -1;
    sd_bus *buses[] = {user, sysbus};
    for (size_t i = 0; i < 2; ++i) {
        if (!buses[i]) continue;
        int r;
        do r = sd_bus_process(buses[i], NULL); while (r > 0);
        if (r < 0 || lost || !sd_bus_is_open(buses[i])) return -1;
    }
    int result = dirty;
    dirty = 0;
    return result;
}

// A host can designate a timestamped power-profile cache and two inputs.
// Never decode a raw device state. On doubt, ask the host's decoder.
int orla_profile(void) {
    const char *cache = getenv("ORLAD_PROFILE_CACHE");
    if (!cache || *cache != '/') return 0;
    struct stat st;
    if (stat(cache, &st) || !S_ISREG(st.st_mode) || st.st_size > 128) return 0;
    const char *dir = getenv("ORLAD_PROFILE_DIR");
    const char *inputs[] = {getenv("ORLAD_STATE_FILE"), getenv("ORLAD_CONFIG_FILE")};
    for (size_t i = 0; i < 2; i++) {
        struct stat src;
        if (!inputs[i]) continue;
        char path[4096];
        if (!dir || *dir != '/' || strchr(inputs[i], '/') ||
            snprintf(path, sizeof(path), "%s/%s", dir, inputs[i]) >= (int)sizeof(path) ||
            stat(path, &src) || src.st_mtime > st.st_mtime ||
            (src.st_mtime == st.st_mtime && src.st_mtim.tv_nsec >= st.st_mtim.tv_nsec)) return 0;
    }
    FILE *f = fopen(cache, "r");
    if (!f) return 0;
    char mode[32], extra;
    long stamp;
    int n = fscanf(f, "%ld %31s %c", &stamp, mode, &extra);
    fclose(f);
    time_t now = time(NULL);
    if (n != 2 || stamp > now || stamp <= now - 120) return 0;
    if (!strcmp(mode, "balanced")) return 16;
    if (!strcmp(mode, "power-saver")) return 32;
    if (!strcmp(mode, "performance")) return 64;
    return 0;
}

int orla_flags(void) {
    if (queue < 0) return 0;
    int flags = 0;
    for (size_t i = 0; i < 3; ++i) {
        struct unit *u = &units[i];
        if (!u->path) continue;
        char *state = NULL;
        if (sd_bus_get_property_string(*u->bus, SYSTEMD, u->path, SYSTEMD ".Unit",
                "ActiveState", NULL, &state) < 0) return -1;
        if (!strcmp(state, "active") || !strcmp(state, "reloading") || !strcmp(state, "refreshing")) flags |= 1 << i;
        free(state);
    }
    if (enabled("ORLAD_MAKO")) {
        char **modes = NULL;
        if (sd_bus_get_property_strv(user, MAKO, MODES, "fr.emersion.Mako", "Modes", NULL, &modes) < 0) return -1;
        for (char **m = modes; *m; ++m) {
            if (!strcmp(*m, "dnd")) flags |= 8;
            free(*m);
        }
        free(modes);
    }
    if (enabled("ORLAD_POWER_PROFILES")) {
        char *mode = NULL;
        if (sd_bus_get_property_string(sysbus, POWER, PROFILE, POWER, "ActiveProfile", NULL, &mode) < 0) return -1;
        if (!strcmp(mode, "balanced")) flags |= 16;
        else if (!strcmp(mode, "power-saver")) flags |= 32;
        else if (!strcmp(mode, "performance")) flags |= 64;
        else flags = -1;
        free(mode);
    }
    return flags;
}

// Explicit, separate sensor reader. Never claim a sensor in status/watch.
#define SENSOR "net.hadess.SensorProxy"
#define DEVICE "/net/hadess/SensorProxy"

// Both devices share a path. In particular a stream of lux changes must not
// make the accelerometer reader query the proxy on every sample.
static int relevant(int light, const char *key) {
    if (light) return !strcmp(key, "HasAmbientLight") || !strcmp(key, "LightLevel") || !strcmp(key, "LightLevelUnit");
    return !strcmp(key, "HasAccelerometer") || !strcmp(key, "AccelerometerOrientation");
}

static int sensor_changed(sd_bus_message *m, void *data, sd_bus_error *error) {
    int light = *(int *)data;
    const char *interface, *key;
    if (sd_bus_message_read(m, "s", &interface) <= 0 || strcmp(interface, SENSOR)) return 0;
    if (sd_bus_message_enter_container(m, 'a', "{sv}") <= 0) return 0;
    while (sd_bus_message_enter_container(m, 'e', "sv") > 0) {
        if (sd_bus_message_read(m, "s", &key) <= 0) return 0;
        if (relevant(light, key)) dirty = 1;
        if (sd_bus_message_skip(m, "v") < 0 || sd_bus_message_exit_container(m) < 0) return 0;
    }
    if (sd_bus_message_exit_container(m) < 0 || sd_bus_message_enter_container(m, 'a', "s") <= 0) return 0;
    while (sd_bus_message_read(m, "s", &key) > 0) {
        if (relevant(light, key)) dirty = 1;
    }
    return 0;
}

static int sensor_sample(sd_bus *bus, int light, char *line, size_t size) {
    int available = 0;
    if (sd_bus_get_property_trivial(bus, SENSOR, DEVICE, SENSOR,
            light ? "HasAmbientLight" : "HasAccelerometer", NULL, 'b', &available) < 0 || !available) return -1;
    if (light) {
        char *unit = NULL;
        double lux;
        if (sd_bus_get_property_string(bus, SENSOR, DEVICE, SENSOR, "LightLevelUnit", NULL, &unit) < 0) return -1;
        int valid = !strcmp(unit, "lux");
        free(unit);
        if (!valid || sd_bus_get_property_trivial(bus, SENSOR, DEVICE, SENSOR, "LightLevel", NULL, 'd', &lux) < 0 ||
                !isfinite(lux) || lux < 0) return -1;
        snprintf(line, size, "{\"version\":1,\"lux\":%.12g}", lux);
    } else {
        char *orientation = NULL;
        if (sd_bus_get_property_string(bus, SENSOR, DEVICE, SENSOR, "AccelerometerOrientation", NULL, &orientation) < 0) return -1;
        if (!strcmp(orientation, "normal") || !strcmp(orientation, "right-up") ||
            !strcmp(orientation, "bottom-up") || !strcmp(orientation, "left-up"))
            snprintf(line, size, "{\"version\":1,\"orientation\":\"%s\"}", orientation);
        else snprintf(line, size, "{\"version\":1,\"orientation\":null}");
        free(orientation);
    }
    return 0;
}

int orla_sensor(int light) {
    sd_bus *bus = NULL;
    char previous[96] = "", line[96];
    if (sd_bus_open_system(&bus) < 0 || sd_bus_set_method_call_timeout(bus, 2000000) < 0 ||
        sd_bus_match_signal(bus, NULL, SENSOR, DEVICE, PROPS, "PropertiesChanged", sensor_changed, &light) < 0 ||
        sd_bus_call_method(bus, SENSOR, DEVICE, SENSOR, light ? "ClaimLight" : "ClaimAccelerometer",
                           NULL, NULL, "") < 0 || watch_owner(bus, SENSOR) < 0) goto done;
    dirty = 1;
    for (;;) {
        int r = sd_bus_process(bus, NULL);
        if (r < 0 || lost) break;
        if (r > 0) continue;
        if (dirty) {
            dirty = 0;
            if (sensor_sample(bus, light, line, sizeof(line)) < 0) break;
            if (strcmp(previous, line)) {
                if (puts(line) < 0 || fflush(stdout)) break;
                strcpy(previous, line);
            }
            continue;
        }
        if (sd_bus_wait(bus, UINT64_MAX) < 0) break;
    }
    sd_bus_call_method(bus, SENSOR, DEVICE, SENSOR, light ? "ReleaseLight" : "ReleaseAccelerometer", NULL, NULL, "");
done:
    sd_bus_close_unref(bus);
    return -1;
}
