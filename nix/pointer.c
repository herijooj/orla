// A single Wayland pointer per open pad. No root, input group or /dev/uinput.
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>
#include "pointer.h"

static struct zwlr_virtual_pointer_manager_v1 *manager;
static void add(void *data, struct wl_registry *registry, uint32_t id,
                const char *name, uint32_t version) {
    if (!strcmp(name, zwlr_virtual_pointer_manager_v1_interface.name))
        manager = wl_registry_bind(registry, id, &zwlr_virtual_pointer_manager_v1_interface, 1);
}
static void remove_global(void *data, struct wl_registry *registry, uint32_t id) {}
static const struct wl_registry_listener listener = {add, remove_global};

static uint32_t now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

int main(void) {
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) return 1;
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !manager) return 1;
    struct zwlr_virtual_pointer_v1 *pointer =
        zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, NULL);
    if (wl_display_roundtrip(display) < 0) return 1;
    char line[80];
    int dragging = 0;
    while (fgets(line, sizeof line, stdin)) {
        int x, y;
        uint32_t t = now();
        if (sscanf(line, "move %d %d", &x, &y) == 2) {
            zwlr_virtual_pointer_v1_motion(pointer, t, wl_fixed_from_int(x), wl_fixed_from_int(y));
        } else if (sscanf(line, "scroll %d", &y) == 1) {
            zwlr_virtual_pointer_v1_axis_source(pointer, WL_POINTER_AXIS_SOURCE_WHEEL);
            zwlr_virtual_pointer_v1_axis_discrete(pointer, t, WL_POINTER_AXIS_VERTICAL_SCROLL,
                                                  wl_fixed_from_int(15 * y), y);
        } else if (!strcmp(line, "drag\n")) {
            dragging = !dragging;
            zwlr_virtual_pointer_v1_button(pointer, t, BTN_LEFT, dragging);
        } else if (!dragging && (!strcmp(line, "left\n") || !strcmp(line, "right\n"))) {
            int button = line[0] == 'l' ? BTN_LEFT : BTN_RIGHT;
            zwlr_virtual_pointer_v1_button(pointer, t, button, WL_POINTER_BUTTON_STATE_PRESSED);
            zwlr_virtual_pointer_v1_frame(pointer);
            zwlr_virtual_pointer_v1_button(pointer, t, button, WL_POINTER_BUTTON_STATE_RELEASED);
        } else if (!strcmp(line, "quit\n")) break;
        zwlr_virtual_pointer_v1_frame(pointer);
        if (wl_display_roundtrip(display) < 0) return 1;
    }
    if (dragging) {
        zwlr_virtual_pointer_v1_button(pointer, now(), BTN_LEFT, WL_POINTER_BUTTON_STATE_RELEASED);
        zwlr_virtual_pointer_v1_frame(pointer);
    }
    zwlr_virtual_pointer_v1_destroy(pointer);
    wl_display_roundtrip(display);
    wl_display_disconnect(display);
    return 0;
}
