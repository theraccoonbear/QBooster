/* Devices: _DEVICES, _DEVICE$, _DEVICEINPUT, _LASTBUTTON, _LASTAXIS,
 * _LASTWHEEL, _BUTTON, _BUTTONCHANGE, _AXIS, _WHEEL (_KEYDOWN and _KEYHIT:
 * qbrt_keys.c).
 *
 * The device table and its event queues are libqb's (device_struct,
 * setupDevice, createDeviceEvent, commitDeviceEvent and the func__device*
 * functions in qb64pe 4.5.0's libqb.cpp; docs/adr/1056-*.md):
 *   - device 1 is the keyboard ([KEYBOARD][BUTTON], 512 buttons), device 2
 *     the mouse ([MOUSE][BUTTON][AXIS][WHEEL], 3 buttons, 2 axes, 3 wheels),
 *     game controllers follow in the order they were first attached
 *     (conformance/input_devices.bas);
 *   - each device holds its previous event, its current event and the events
 *     queued after them; a new event starts as a copy of the newest one, with
 *     one value changed, and carries a program-wide sequence number;
 *   - _DEVICEINPUT with no argument makes the device with the oldest queued
 *     event current and returns its number, or returns 0 with no device
 *     selected; with a device number it selects that device and returns -1
 *     when it had an event queued, else 0 (conformance/input_select.bas);
 *   - _BUTTON, _BUTTONCHANGE, _AXIS and _WHEEL read the selected device's
 *     current event; _BUTTONCHANGE compares it with the previous one;
 *   - the mouse's events come from qbrt_mouse.c; the keyboard has none, as
 *     on Linux libqb reports key states to it only under Windows
 *     (reportKeyState; conformance/win_mouse_device.bas).
 * Controllers come from the backend (platform.h, qbrt_plat_pad_poll) and are
 * named and numbered as game_controller.cpp's onDeviceAttached does. */
#include "qbrt.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

enum { DEV_CONTROLLER = 1, DEV_KEYBOARD = 2, DEV_MOUSE = 3 };
#define QUEUED_EVENTS_LIMIT 1024 /* game_controller.h */

typedef struct device {
    int type;
    char *name;
    int connected;
    int32_t lastbutton, lastaxis, lastwheel;
    int32_t max_events, queued_events, event_size;
    uint8_t *events; /* axes (float), wheels (float), buttons (byte), sequence (int64) */
    int pad;         /* the backend's controller id */
    int vendor, product;
} device;

static device *devs;      /* index 0 unused */
static int32_t dev_last, dev_cap;
static int32_t selected;  /* device_selected */
static int64_t event_seq; /* device_event_index */

static void *xrealloc(void *p, size_t n) {
    p = realloc(p, n ? n : 1);
    if (!p)
        abort();
    return p;
}

static char *xstrdup(const char *s) {
    size_t n = strlen(s) + 1;
    return memcpy(xrealloc(NULL, n), s, n);
}

static uint8_t *ev_at(device *d, int32_t ev) {
    return d->events + (size_t)ev * (size_t)d->event_size;
}

static float ev_float(device *d, int32_t ev, int32_t slot) {
    float f;
    memcpy(&f, ev_at(d, ev) + 4 * slot, 4);
    return f;
}

static void set_float(device *d, int32_t ev, int32_t slot, float v) {
    memcpy(ev_at(d, ev) + 4 * slot, &v, 4);
}

static uint8_t *ev_button(device *d, int32_t ev, int32_t i) {
    return ev_at(d, ev) + 4 * (d->lastaxis + d->lastwheel) + i;
}

static int64_t ev_seq(device *d, int32_t ev) {
    int64_t s;
    memcpy(&s, ev_at(d, ev) + d->event_size - 8, 8);
    return s;
}

/* setupDevice: the event size rounded up to 8 bytes, with room for the
 * sequence number; a zeroed previous and current event. */
static void setup_device(device *d) {
    int32_t size = d->lastaxis * 4 + d->lastwheel * 4 + d->lastbutton + 8 + 7;
    d->event_size = size - (size & 7);
    d->events = calloc(2, (size_t)d->event_size);
    if (!d->events)
        abort();
    d->max_events = 2;
    d->queued_events = 2;
    d->connected = 1;
}

static device *new_device(void) {
    if (dev_last + 1 >= dev_cap) {
        dev_cap = dev_cap ? dev_cap * 2 : 8;
        devs = xrealloc(devs, (size_t)dev_cap * sizeof *devs);
    }
    dev_last++;
    memset(&devs[dev_last], 0, sizeof *devs);
    return &devs[dev_last];
}

/* The keyboard and the mouse, as libqb's main() sets them up. */
static void core_init(void) {
    device *d;
    if (dev_last)
        return;
    d = new_device();
    d->type = DEV_KEYBOARD;
    d->name = xstrdup("[KEYBOARD][BUTTON]");
    d->lastbutton = 512;
    setup_device(d);
    d = new_device();
    d->type = DEV_MOUSE;
    d->name = xstrdup("[MOUSE][BUTTON][AXIS][WHEEL]");
    d->lastbutton = 3;
    d->lastaxis = 2;
    d->lastwheel = 3;
    setup_device(d);
}

/* createDeviceEvent: a copy of the newest event with the next sequence
 * number; past QUEUED_EVENTS_LIMIT the oldest slot is dropped. Returns the
 * new event's index, which counts once commit_event() is called. */
static int32_t create_event(device *d) {
    int64_t seq = event_seq++;
    if (d->queued_events == d->max_events) {
        if (d->max_events >= QUEUED_EVENTS_LIMIT) {
            memmove(d->events, ev_at(d, 1), (size_t)(d->queued_events - 1) * (size_t)d->event_size);
            d->queued_events--;
        } else {
            d->max_events *= 2;
            d->events = xrealloc(d->events, (size_t)d->max_events * (size_t)d->event_size);
        }
    }
    memmove(ev_at(d, d->queued_events), ev_at(d, d->queued_events - 1), (size_t)d->event_size);
    memcpy(ev_at(d, d->queued_events) + d->event_size - 8, &seq, 8);
    return d->queued_events;
}

static void commit_event(device *d) {
    d->queued_events++;
}

/* Device dev when index is below its count of buttons (kind 0), axes (1)
 * or wheels (2), else NULL. */
static device *event_target(int32_t dev, int32_t index, int kind) {
    device *d;
    int32_t max;
    core_init();
    if (dev < 1 || dev > dev_last)
        return NULL;
    d = &devs[dev];
    max = kind == 0 ? d->lastbutton : kind == 1 ? d->lastaxis : d->lastwheel;
    return index >= 0 && index < max ? d : NULL;
}

void qbrt_device_event_button(int32_t dev, int32_t index, int down) {
    device *d = event_target(dev, index, 0);
    if (!d)
        return;
    *ev_button(d, create_event(d), index) = (uint8_t)(down != 0);
    commit_event(d);
}

void qbrt_device_event_axis(int32_t dev, int32_t index, float value) {
    device *d = event_target(dev, index, 1);
    if (!d)
        return;
    set_float(d, create_event(d), index, value);
    commit_event(d);
}

void qbrt_device_event_wheel(int32_t dev, int32_t index, float value) {
    device *d = event_target(dev, index, 2);
    if (!d)
        return;
    set_float(d, create_event(d), d->lastaxis + index, value);
    commit_event(d);
}

void qbrt_device_event_xy(int32_t dev, float x, float y) {
    device *d = event_target(dev, 1, 1);
    int32_t ev;
    if (!d)
        return;
    ev = create_event(d);
    set_float(d, ev, 0, x);
    set_float(d, ev, 1, y);
    commit_event(d);
}

int qbrt_device_button_state(int32_t dev, int32_t index) {
    device *d = event_target(dev, index, 0);
    return d ? *ev_button(d, d->queued_events - 1, index) : 0;
}

/* ---- game controllers (game_controller.cpp) ------------------------------ */

/* onDeviceAttached: a disconnected controller with the same vendor, product,
 * axis and button counts gets its slot back and loses "[DISCONNECTED]";
 * anything else is a new device named "[CONTROLLER][[NAME][<name>]]" plus
 * [BUTTON] and [AXIS] when it has them. */
static void pad_attached(const qbrt_pad_event *ev) {
    const char *desc = ev->name ? ev->name : "";
    int32_t buttons = ev->buttons > 0 ? ev->buttons : 0, axes = ev->axes > 0 ? ev->axes : 0;
    device *d;
    char *name;
    for (int32_t i = 1; i <= dev_last; i++) {
        d = &devs[i];
        if (d->type == DEV_CONTROLLER && !d->connected && d->product == ev->product && d->vendor == ev->vendor &&
            d->lastaxis == axes && d->lastbutton == buttons) {
            d->pad = ev->pad;
            d->connected = 1;
            d->name[strlen(d->name) - 14] = 0;
            return;
        }
    }
    d = new_device();
    d->type = DEV_CONTROLLER;
    d->pad = ev->pad;
    d->vendor = ev->vendor;
    d->product = ev->product;
    d->lastbutton = buttons;
    d->lastaxis = axes;
    name = xrealloc(NULL, strlen(desc) + 40);
    strcpy(name, "[CONTROLLER][[NAME][");
    strcat(name, desc);
    strcat(name, "]]");
    if (d->lastbutton)
        strcat(name, "[BUTTON]");
    if (d->lastaxis)
        strcat(name, "[AXIS]");
    d->name = name;
    setup_device(d);
}

/* onDeviceRemoved: the slot stays, its name gains "[DISCONNECTED]". */
static void pad_removed(const qbrt_pad_event *ev) {
    for (int32_t i = 1; i <= dev_last; i++) {
        device *d = &devs[i];
        if (d->type == DEV_CONTROLLER && d->pad == ev->pad && d->connected) {
            size_t n = strlen(d->name);
            d->name = xrealloc(d->name, n + 15);
            memcpy(d->name + n, "[DISCONNECTED]", 15);
            d->connected = 0;
        }
    }
}

/* onButtonDown, onButtonUp, onAxisMoved (axis values clamped to -1..1). */
static void pad_input(const qbrt_pad_event *ev) {
    float v = ev->value;
    for (int32_t i = 1; i <= dev_last; i++) {
        device *d = &devs[i];
        if (d->type != DEV_CONTROLLER || d->pad != ev->pad || !d->connected)
            continue;
        if (ev->type == QBRT_PAD_BUTTON) {
            qbrt_device_event_button(i, ev->index, v != 0);
        } else {
            if (v > 1.0f)
                v = 1.0f;
            if (v < -1.0f)
                v = -1.0f;
            qbrt_device_event_axis(i, ev->index, v);
        }
    }
}

/* The core devices, then whatever the backend has reported since: the
 * mouse's events (qbrt_mouse.c) and the controllers'. */
static void devices_init(void) {
    qbrt_pad_event ev;
    core_init();
    qbrt_input_pump(); /* its poll yield covers the controllers too */
    while (qbrt_plat_pad_poll(&ev)) {
        switch (ev.type) {
        case QBRT_PAD_ADDED:
            pad_attached(&ev);
            break;
        case QBRT_PAD_REMOVED:
            pad_removed(&ev);
            break;
        case QBRT_PAD_BUTTON:
        case QBRT_PAD_AXIS:
            pad_input(&ev);
            break;
        }
    }
}

/* ---- the functions ------------------------------------------------------- */

/* The device a function reads: d itself when passed, else the selected one.
 * Outside 1 to _DEVICES: error 5 and NULL (libqb then reads an unset slot,
 * which holds zeros). */
static device *device_arg(int32_t d, int32_t passed) {
    devices_init();
    if (!(passed & 1))
        d = selected;
    if (d < 1 || d > dev_last) {
        qbrt_error(5);
        return NULL;
    }
    return &devs[d];
}

int32_t qbrt_devices(void) {
    devices_init();
    return dev_last;
}

qbrt_str *qbrt_device(int32_t d, int32_t passed) {
    device *dv = device_arg(d, passed);
    if (!dv)
        return qbrt_str_lit("", 0);
    return qbrt_str_lit(dv->name, (int32_t)strlen(dv->name));
}

/* func__deviceinput */
int32_t qbrt_deviceinput(int32_t d, int32_t passed) {
    int32_t retval = -1;
    device *dv;
    devices_init();
    selected = -1;
    if (!(passed & 1)) {
        int64_t lowest = 0;
        int32_t found = -1;
        for (int32_t i = 1; i <= dev_last; i++) {
            dv = &devs[i];
            if (dv->queued_events > 2 && (found == -1 || ev_seq(dv, 2) < lowest)) {
                found = i;
                lowest = ev_seq(dv, 2);
            }
        }
        if (found == -1)
            return 0;
        d = retval = found;
    }
    selected = d;
    if (d < 1 || d > dev_last) {
        qbrt_error(5);
        return 0;
    }
    dv = &devs[d];
    if (dv->queued_events > 2) {
        memmove(dv->events, ev_at(dv, 1), (size_t)(dv->queued_events - 1) * (size_t)dv->event_size);
        dv->queued_events--;
        return retval;
    }
    return 0;
}

int32_t qbrt_lastbutton(int32_t d, int32_t passed) {
    device *dv = device_arg(d, passed);
    return dv ? dv->lastbutton : 0;
}

int32_t qbrt_lastaxis(int32_t d, int32_t passed) {
    device *dv = device_arg(d, passed);
    return dv ? dv->lastaxis : 0;
}

int32_t qbrt_lastwheel(int32_t d, int32_t passed) {
    device *dv = device_arg(d, passed);
    return dv ? dv->lastwheel : 0;
}

/* The selected device when n (1 when not passed) is within 1 to its count
 * of buttons (kind 0), axes (1) or wheels (2); else error 5 and NULL. These read the
 * selected event only, so they do not fetch the backend's new events. */
static device *selected_item(int32_t *n, int32_t passed, int kind) {
    device *dv;
    int32_t max;
    core_init();
    if (selected < 1 || selected > dev_last) {
        qbrt_error(5);
        return NULL;
    }
    dv = &devs[selected];
    if (!(passed & 1))
        *n = 1;
    max = kind == 0 ? dv->lastbutton : kind == 1 ? dv->lastaxis : dv->lastwheel;
    if (*n < 1 || *n > max) {
        qbrt_error(5);
        return NULL;
    }
    return dv;
}

int32_t qbrt_button(int32_t n, int32_t passed) {
    device *dv = selected_item(&n, passed, 0);
    return dv && *ev_button(dv, 1, n - 1) ? -1 : 0;
}

int32_t qbrt_buttonchange(int32_t n, int32_t passed) {
    device *dv = selected_item(&n, passed, 0);
    int v, old;
    if (!dv)
        return 0;
    v = *ev_button(dv, 1, n - 1);
    old = *ev_button(dv, 0, n - 1);
    return v > old ? -1 : v < old ? 1 : 0;
}

float qbrt_axis(int32_t n, int32_t passed) {
    device *dv = selected_item(&n, passed, 1);
    return dv ? ev_float(dv, 1, n - 1) : 0;
}

float qbrt_wheel(int32_t n, int32_t passed) {
    device *dv = selected_item(&n, passed, 2);
    return dv ? ev_float(dv, 1, dv->lastaxis + n - 1) : 0;
}
