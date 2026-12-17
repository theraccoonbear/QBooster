/*
 * sdl2 backend: game controllers through SDL's joystick API, reported as
 * qbrt_plat_pad_poll events numbered as qb64pe numbers them
 * (docs/adr/1056-*.md).
 *
 * qb64pe on Linux reads evdev through libstem_gamepad (Gamepad_linux.c,
 * Gamepad_detectDevices and deviceThread): it lists a node with EV_KEY,
 * EV_ABS, ABS_X, ABS_Y and one of BTN_TRIGGER, BTN_A, BTN_1; names it with
 * EVIOCGNAME; numbers its axes in ABS code order, hats included, skipping an
 * axis whose minimum equals its maximum; numbers its buttons in key code
 * order from BTN_MISC; scales an axis to (value - min) / (max - min) * 2 - 1;
 * and reports nothing until a value changes.
 *
 * SDL's Linux driver (SDL 2.30 src/joystick/linux/SDL_sysjoystick.c,
 * ConfigJoystick) numbers buttons from BTN_JOYSTICK up and then from 0, its
 * axes in ABS code order without the hats, and turns each hat pair into a
 * hat. On Linux this file opens the joystick's evdev node (SDL_JoystickPath)
 * to read the codes and ranges, and translates SDL's numbers and values
 * back to libstem's: an SDL axis value to the evdev value it came from, a
 * hat to its two axes. The hints below make SDL's side predictable: no
 * HIDAPI drivers (they number differently and libstem never uses them),
 * every hat pair a digital hat with no dead zone, no axis dead zones, input
 * without focus. When the node cannot be read, or SDL's counts differ from
 * the ones worked out here, and on other systems, SDL's numbering is used
 * as is with each hat appended as two axes.
 *
 * Events SDL makes while opening a joystick (its initial state), and the
 * initial axis values it sends before an axis's first change, are dropped:
 * libstem reports neither. Controllers from QBRT_PADS (the headless
 * backend's script) come first; SDL's controller ids are offset so the two
 * never clash.
 *
 * Like sdl2.c, this file is the backend's host side: program.c reaches it
 * only through qbrt_sdl2_op_pad_poll and qbrt_sdl2_op_shutdown.
 */
#define _XOPEN_SOURCE 700
#define SDL_MAIN_HANDLED
#include <SDL.h>

#include "../../platform.h"
#include "layer.h"
#include "pads.h"
#include "touch.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef __SWITCH__
#include "switch_host.h"
#endif

#ifdef __linux__
#include <fcntl.h>
#include <linux/input.h>
#include <sys/ioctl.h>
#include <unistd.h>
#endif

#define PAD_ID_BASE (1 << 20)
#define MAX_HATS 4

typedef struct pad {
    SDL_Joystick *js;
    SDL_JoystickID id;
    Uint32 opened;      /* SDL_GetTicks() once open */
    int nbtn, nax, nhat; /* SDL's counts */
    int *btn_map;       /* SDL button -> reported button, -1 none */
    int *ax_map;        /* SDL axis -> reported axis, -1 none */
    int *ax_min, *ax_max; /* evdev range of each SDL axis; equal: unknown */
    Uint8 *ax_seen;     /* the axis has had an event */
    int hat_x[MAX_HATS], hat_y[MAX_HATS];          /* reported axes, -1 none */
    int hat_min[MAX_HATS][2], hat_max[MAX_HATS][2]; /* evdev ranges */
    Uint8 hat_val[MAX_HATS];
    char name[128];
    int buttons, axes, vendor, product;
    int mapped;         /* a Switch or Vita controller, reported as an xpad (mapped_layout) */
    int map_dpad[4];    /* its d-pad held: left, up, right, down */
    unsigned map_down;  /* its buttons held, by SDL number */
} pad;

static pad **pads;
static int npads;
static int state; /* 1 joystick subsystem up, -1 failed, 0 not tried */

typedef struct queued {
    qbrt_pad_event ev;
    char name[128];
} queued;

static queued *queue;
static size_t q_head, q_len, q_cap;
static char cur_name[128];

static void *xcalloc(size_t n, size_t size) {
    void *p = calloc(n ? n : 1, size);
    if (!p)
        abort();
    return p;
}

static void push(const qbrt_pad_event *ev, const char *name) {
    queued *q;
    if (q_len == q_cap) {
        size_t cap = q_cap ? q_cap * 2 : 64;
        queued *nq = xcalloc(cap, sizeof *nq);
        for (size_t i = 0; i < q_len; i++)
            nq[i] = queue[(q_head + i) % q_cap];
        free(queue);
        queue = nq;
        q_cap = cap;
        q_head = 0;
    }
    q = &queue[(q_head + q_len) % q_cap];
    q->ev = *ev;
    snprintf(q->name, sizeof q->name, "%s", name ? name : "");
    q_len++;
}

static void push_input(pad *p, int type, int index, float value) {
    qbrt_pad_event ev;
    if (index < 0)
        return;
    memset(&ev, 0, sizeof ev);
    ev.type = type;
    ev.pad = PAD_ID_BASE + (int)p->id;
    ev.index = index;
    ev.value = value;
    push(&ev, NULL);
}

/* SDL's own numbering: buttons and axes as they are, each hat two axes
 * after them. */
static void plain_layout(pad *p) {
    const char *n = SDL_JoystickName(p->js);
    for (int i = 0; i < p->nbtn; i++)
        p->btn_map[i] = i;
    for (int i = 0; i < p->nax; i++) {
        p->ax_map[i] = i;
        p->ax_min[i] = p->ax_max[i] = 0;
    }
    for (int k = 0; k < p->nhat && k < MAX_HATS; k++) {
        p->hat_x[k] = p->nax + 2 * k;
        p->hat_y[k] = p->nax + 2 * k + 1;
        p->hat_min[k][0] = p->hat_min[k][1] = -1;
        p->hat_max[k][0] = p->hat_max[k][1] = 1;
    }
    snprintf(p->name, sizeof p->name, "%s", n ? n : "");
    p->buttons = p->nbtn;
    p->axes = p->nax + 2 * (p->nhat < MAX_HATS ? p->nhat : MAX_HATS);
    p->vendor = SDL_JoystickGetVendor(p->js);
    p->product = SDL_JoystickGetProduct(p->js);
}

#ifdef __linux__
#define NBITS(n) (((n) + 8 * sizeof(unsigned long) - 1) / (8 * sizeof(unsigned long)))
static int bit(const unsigned long *a, int i) {
    return (int)((a[i / (8 * sizeof(unsigned long))] >> (i % (8 * sizeof(unsigned long)))) & 1);
}

/* libstem's layout from the evdev node. Returns 1 when it replaces SDL's
 * numbering, 0 to keep SDL's, -1 when libstem would not list the device. */
static int evdev_layout(pad *p) {
    const char *path = SDL_JoystickPath(p->js);
    unsigned long evbit[NBITS(EV_CNT)], keybit[NBITS(KEY_CNT)], absbit[NBITS(ABS_CNT)];
    static int abs_index[ABS_CNT], key_index[KEY_CNT];
    static struct input_absinfo info[ABS_CNT];
    struct input_id id;
    char name[128];
    int fd, n, j, k;
    if (!path || strncmp(path, "/dev/input/event", 16) != 0)
        return 0;
    fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return 0;
    memset(evbit, 0, sizeof evbit);
    memset(keybit, 0, sizeof keybit);
    memset(absbit, 0, sizeof absbit);
    if (ioctl(fd, EVIOCGBIT(0, sizeof evbit), evbit) < 0 || ioctl(fd, EVIOCGBIT(EV_KEY, sizeof keybit), keybit) < 0 ||
        ioctl(fd, EVIOCGBIT(EV_ABS, sizeof absbit), absbit) < 0) {
        close(fd);
        return 0;
    }
    if (!bit(evbit, EV_KEY) || !bit(evbit, EV_ABS) || !bit(absbit, ABS_X) || !bit(absbit, ABS_Y) ||
        (!bit(keybit, BTN_TRIGGER) && !bit(keybit, BTN_A) && !bit(keybit, BTN_1))) {
        close(fd);
        return -1;
    }
    memset(name, 0, sizeof name);
    if (ioctl(fd, EVIOCGNAME(sizeof name - 1), name) <= 0)
        snprintf(name, sizeof name, "%s", path);
    if (ioctl(fd, EVIOCGID, &id) != 0)
        id.vendor = id.product = 0;
    n = 0;
    for (int c = 0; c < ABS_CNT; c++) {
        abs_index[c] = -1;
        if (bit(absbit, c) && ioctl(fd, EVIOCGABS(c), &info[c]) >= 0 && info[c].minimum != info[c].maximum)
            abs_index[c] = n++;
    }
    p->axes = n;
    n = 0;
    for (int c = BTN_MISC; c < KEY_CNT; c++)
        key_index[c] = bit(keybit, c) ? n++ : -1;
    p->buttons = n;
    close(fd);

    j = 0;
    for (int c = BTN_JOYSTICK; c < KEY_MAX; c++)
        if (bit(keybit, c) && j < p->nbtn)
            p->btn_map[j++] = key_index[c];
    for (int c = 0; c < BTN_JOYSTICK; c++)
        if (bit(keybit, c) && j < p->nbtn)
            p->btn_map[j++] = c >= BTN_MISC ? key_index[c] : -1;
    if (j != p->nbtn)
        return 0;
    k = 0;
    for (int c = ABS_HAT0X; c <= ABS_HAT3Y; c += 2) {
        if (!bit(absbit, c) && !bit(absbit, c + 1))
            continue;
        if (k < MAX_HATS) {
            p->hat_x[k] = abs_index[c];
            p->hat_y[k] = abs_index[c + 1];
            p->hat_min[k][0] = info[c].minimum;
            p->hat_max[k][0] = info[c].maximum;
            p->hat_min[k][1] = info[c + 1].minimum;
            p->hat_max[k][1] = info[c + 1].maximum;
        }
        k++;
    }
    if (k != p->nhat)
        return 0;
    j = 0;
    for (int c = 0; c < ABS_MAX; c++) {
        if (c >= ABS_HAT0X && c <= ABS_HAT3Y)
            continue;
        if (bit(absbit, c) && j < p->nax) {
            p->ax_map[j] = abs_index[c];
            p->ax_min[j] = abs_index[c] >= 0 ? info[c].minimum : 0;
            p->ax_max[j] = abs_index[c] >= 0 ? info[c].maximum : 0;
            j++;
        }
    }
    if (j != p->nax)
        return 0;
    snprintf(p->name, sizeof p->name, "%s", name);
    p->vendor = id.vendor;
    p->product = id.product;
    return 1;
}
#endif

/* The libstem value of an evdev value in min..max. */
static float scaled(int value, int min, int max) {
    return (value - min) / (float)(max - min) * 2.0f - 1.0f;
}

/* An SDL axis value back to the evdev value SDL scaled it from (SDL's
 * AxisCorrect without dead zones: floor((value - min) * 65535 / (max - min)
 * - 32768 + 0.5)), then scaled as libstem scales it. With no known range,
 * SDL's value scaled from its own range. */
static float axis_value(const pad *p, int i, Sint16 v) {
    int min = p->ax_min[i], max = p->ax_max[i];
    double raw;
    if (min == max)
        return (float)((v + 32768.0) / 65535.0 * 2.0 - 1.0);
    raw = floor((v + 32768.0) / (65535.0f / (float)(max - min)) + 0.5);
    if (raw < 0)
        raw = 0;
    if (raw > (double)max - min)
        raw = (double)max - min;
    return scaled(min + (int)raw, min, max);
}

/* One hat direction (-1, 0, 1) as the evdev value at that end of the
 * axis's range, scaled. */
static float hat_value(int dir, int min, int max) {
    int raw = dir < 0 ? min : dir > 0 ? max : (min <= 0 && max >= 0 ? 0 : min + (max - min) / 2);
    return scaled(raw, min, max);
}

static pad *find(SDL_JoystickID id) {
    for (int i = 0; i < npads; i++)
        if (pads[i]->id == id)
            return pads[i];
    return NULL;
}

#if defined(__SWITCH__) || defined(__vita__)
#define MAP_AXIS 0x100
#define MAP_DPAD 0x200
#ifdef __SWITCH__
/* SDL's Switch driver (devkitPro's switch-sdl2 2.28.5) lists 8 controllers,
 * attached or not, each "Switch Controller" with 28 buttons and 4 axes,
 * its buttons numbered by Nintendo's labels: 0 A, 1 B, 2 X, 3 Y, 4 and 5
 * the sticks pressed, 6 L, 7 R, 8 ZL, 9 ZR, 10 Plus, 11 Minus, 12 to 15
 * the d-pad left, up, right, down, then the sticks' directions and SL/SR.
 * A single sideways Joy-Con is remapped into the same places: its face
 * buttons by where they sit, its stick as the d-pad, SL and SR as ZL and ZR,
 * the stick pressed as Plus. Each attached controller is reported as the
 * touch pad and the libretro core report theirs, an Xbox 360 pad under xpad
 * (docs/adr/1056-*.md), by position as RetroArch's Switch driver gives the
 * RetroPad (libretro.c): the bottom face button (B) is button 1 (A), the
 * right one (A) 2 (B), the left (Y) 3 (X), the top (X) 4 (Y), L and R 5 and
 * 6, Minus 7 (Back), Plus 8 (Start), the sticks pressed 10 and 11; ZL and
 * ZR the triggers, axes 3 and 6 (xpad's 0 to 255); the sticks axes 1, 2, 4
 * and 5; the d-pad axes 7 and 8 (docs/adr/1383-*.md). */
#define SW_PADS 8
#define MAP_NBUTTONS 16
static const int mapped_buttons[MAP_NBUTTONS] = {
    1, 0, 3, 2, 9, 10, 4, 5, MAP_AXIS | 2, MAP_AXIS | 5, 7, 6, MAP_DPAD | 0, MAP_DPAD | 1, MAP_DPAD | 2, MAP_DPAD | 3,
};
/* SDL's axes 0 to 3 as reported (zero-based) */
static const int mapped_axes[4] = {0, 1, 3, 4};
#else
/* SDL's Vita driver (vitasdk's SDL2 2.32.8) lists the built-in controller
 * "PSVita Controller" and, when the system reports them at start, up to
 * three more, each with 16 buttons, 6 axes and no hat; its game controller
 * mapping (libSDL2.a's built-in database) is the order here: 0 triangle,
 * 1 circle, 2 cross, 3 square, 4 and 5 L1 and R1, 6 down, 7 left, 8 up,
 * 9 right, 10 select, 11 start, 12 and 13 L2 and R2 as buttons, 14 and 15
 * the sticks pressed; axes 0 to 3 the left and right sticks, 4 and 5 the
 * triggers (-32768 released). Each controller is reported as the touch pad
 * and the libretro core report theirs, an Xbox 360 pad under xpad
 * (docs/adr/1056-*.md), by position as the Switch's controllers are: cross
 * (the bottom face button) is button 1 (A), circle 2 (B), square 3 (X),
 * triangle 4 (Y), L and R 5 and 6, select 7 (Back), start 8 (Start), the
 * sticks pressed 10 and 11; the triggers axes 3 and 6; the sticks axes 1, 2,
 * 4 and 5; the d-pad axes 7 and 8. The handheld's own L and R are SCE_CTRL's
 * L1 and R1 or L2 and R2 (not found out here which the system sets), so both
 * pairs are L and R: a button is down while either is (docs/adr/1442-*.md). */
#define MAP_NBUTTONS 16
static const int mapped_buttons[MAP_NBUTTONS] = {
    3, 1, 0, 2, 4, 5, MAP_DPAD | 3, MAP_DPAD | 0, MAP_DPAD | 1, MAP_DPAD | 2, 6, 7, 4, 5, 9, 10,
};
/* SDL's axes 0 to 5 as reported (zero-based): the triggers are 2 and 5 */
static const int mapped_axes[6] = {0, 1, 3, 4, 2, 5};
#endif

static void mapped_layout(pad *p) {
    for (int i = 0; i < p->nbtn; i++)
        p->btn_map[i] = -1;
    for (int i = 0; i < p->nax; i++) {
        p->ax_map[i] = i < (int)(sizeof mapped_axes / sizeof *mapped_axes) ? mapped_axes[i] : -1;
        p->ax_min[i] = p->ax_max[i] = 0;
    }
    snprintf(p->name, sizeof p->name, "%s", "Microsoft X-Box 360 pad");
    p->buttons = 11;
    p->axes = 8;
    p->vendor = 0x045e;
    p->product = 0x028e;
    p->mapped = 1;
}

/* Whether a reported button is down: any SDL button that maps to it. */
static int mapped_held(const pad *p, int m) {
    for (int i = 0; i < MAP_NBUTTONS; i++)
        if (mapped_buttons[i] == m && (p->map_down >> i & 1))
            return 1;
    return 0;
}

static void mapped_button(pad *p, int b, int down) {
    int m, x, y, was;
    if (b < 0 || b >= MAP_NBUTTONS)
        return;
    m = mapped_buttons[b];
    if (m & MAP_DPAD) {
        x = p->map_dpad[2] - p->map_dpad[0];
        y = p->map_dpad[3] - p->map_dpad[1];
        p->map_dpad[m & 3] = down;
        if (p->map_dpad[2] - p->map_dpad[0] != x)
            push_input(p, QBRT_PAD_AXIS, 6, hat_value(p->map_dpad[2] - p->map_dpad[0], -1, 1));
        if (p->map_dpad[3] - p->map_dpad[1] != y)
            push_input(p, QBRT_PAD_AXIS, 7, hat_value(p->map_dpad[3] - p->map_dpad[1], -1, 1));
    } else if (m & MAP_AXIS) {
        push_input(p, QBRT_PAD_AXIS, m & 0xff, scaled(down ? 255 : 0, 0, 255));
    } else {
        was = mapped_held(p, m);
        p->map_down = down ? p->map_down | 1u << b : p->map_down & ~(1u << b);
        if (mapped_held(p, m) != was)
            push_input(p, QBRT_PAD_BUTTON, m, down ? 1.0f : 0.0f);
    }
}
#endif

static void pad_free(pad *p) {
    SDL_JoystickClose(p->js);
    free(p->btn_map);
    free(p->ax_map);
    free(p->ax_min);
    free(p->ax_max);
    free(p->ax_seen);
    free(p);
}

static void pad_open(int device_index) {
    qbrt_pad_event ev;
    SDL_Joystick *js = SDL_JoystickOpen(device_index);
    pad *p;
    int layout = 0;
    if (!js)
        return;
    if (find(SDL_JoystickInstanceID(js))) {
        SDL_JoystickClose(js);
        return;
    }
    p = xcalloc(1, sizeof *p);
    p->js = js;
    p->id = SDL_JoystickInstanceID(js);
    p->nbtn = SDL_JoystickNumButtons(js) > 0 ? SDL_JoystickNumButtons(js) : 0;
    p->nax = SDL_JoystickNumAxes(js) > 0 ? SDL_JoystickNumAxes(js) : 0;
    p->nhat = SDL_JoystickNumHats(js) > 0 ? SDL_JoystickNumHats(js) : 0;
    p->btn_map = xcalloc((size_t)p->nbtn, sizeof(int));
    p->ax_map = xcalloc((size_t)p->nax, sizeof(int));
    p->ax_min = xcalloc((size_t)p->nax, sizeof(int));
    p->ax_max = xcalloc((size_t)p->nax, sizeof(int));
    p->ax_seen = xcalloc((size_t)p->nax, 1);
    for (int k = 0; k < MAX_HATS; k++)
        p->hat_x[k] = p->hat_y[k] = -1;
#ifdef __linux__
    layout = evdev_layout(p);
#endif
#if defined(__SWITCH__) || defined(__vita__)
    mapped_layout(p);
    layout = 1;
#endif
    if (layout < 0) {
        pad_free(p);
        return;
    }
    if (layout == 0)
        plain_layout(p);
    p->opened = SDL_GetTicks();
    pads = realloc(pads, (size_t)(npads + 1) * sizeof *pads);
    if (!pads)
        abort();
    pads[npads++] = p;
    memset(&ev, 0, sizeof ev);
    ev.type = QBRT_PAD_ADDED;
    ev.pad = PAD_ID_BASE + (int)p->id;
    ev.buttons = p->buttons;
    ev.axes = p->axes;
    ev.vendor = p->vendor;
    ev.product = p->product;
    push(&ev, p->name);
}

static void pad_close(SDL_JoystickID id) {
    qbrt_pad_event ev;
    for (int i = 0; i < npads; i++) {
        if (pads[i]->id != id)
            continue;
        pad_free(pads[i]);
        pads[i] = pads[--npads];
        memset(&ev, 0, sizeof ev);
        ev.type = QBRT_PAD_REMOVED;
        ev.pad = PAD_ID_BASE + (int)id;
        push(&ev, NULL);
        return;
    }
}

/* SDL holds back the value an axis had when the joystick was opened and
 * sends it just before the axis's first change (SDL_PrivateJoystickAxis);
 * libstem has no such event. */
static int initial_replay(pad *p, int axis, Sint16 value) {
    Sint16 initial;
    if (p->ax_seen[axis])
        return 0;
    p->ax_seen[axis] = 1;
    return SDL_JoystickGetAxisInitialState(p->js, axis, &initial) && initial == value;
}

static void hat_moved(pad *p, int k, Uint8 v) {
    int ox, oy, x, y;
    if (k < 0 || k >= MAX_HATS)
        return;
    ox = p->hat_val[k] & SDL_HAT_LEFT ? -1 : p->hat_val[k] & SDL_HAT_RIGHT ? 1 : 0;
    oy = p->hat_val[k] & SDL_HAT_UP ? -1 : p->hat_val[k] & SDL_HAT_DOWN ? 1 : 0;
    x = v & SDL_HAT_LEFT ? -1 : v & SDL_HAT_RIGHT ? 1 : 0;
    y = v & SDL_HAT_UP ? -1 : v & SDL_HAT_DOWN ? 1 : 0;
    p->hat_val[k] = v;
    if (x != ox)
        push_input(p, QBRT_PAD_AXIS, p->hat_x[k], hat_value(x, p->hat_min[k][0], p->hat_max[k][0]));
    if (y != oy)
        push_input(p, QBRT_PAD_AXIS, p->hat_y[k], hat_value(y, p->hat_min[k][1], p->hat_max[k][1]));
}

void qbrt_sdl2_pad_event(const SDL_Event *e) {
    pad *p;
    if (state != 1)
        return;
    switch (e->type) {
#ifndef __SWITCH__
    /* on the Switch, switch_scan opens and closes them */
    case SDL_JOYDEVICEADDED:
        pad_open(e->jdevice.which);
        break;
    case SDL_JOYDEVICEREMOVED:
        pad_close(e->jdevice.which);
        break;
#endif
    case SDL_JOYAXISMOTION:
        p = find(e->jaxis.which);
        if (p && e->jaxis.timestamp > p->opened && e->jaxis.axis < p->nax && !initial_replay(p, e->jaxis.axis, e->jaxis.value))
            push_input(p, QBRT_PAD_AXIS, p->ax_map[e->jaxis.axis], axis_value(p, e->jaxis.axis, e->jaxis.value));
        break;
    case SDL_JOYHATMOTION:
        p = find(e->jhat.which);
        if (p && e->jhat.timestamp > p->opened)
            hat_moved(p, e->jhat.hat, e->jhat.value);
        else if (p && e->jhat.hat < MAX_HATS)
            p->hat_val[e->jhat.hat] = e->jhat.value;
        break;
    case SDL_JOYBUTTONDOWN:
    case SDL_JOYBUTTONUP:
        p = find(e->jbutton.which);
#if defined(__SWITCH__) || defined(__vita__)
        if (p && e->jbutton.timestamp > p->opened)
            mapped_button(p, e->jbutton.button, e->jbutton.state == SDL_PRESSED);
#else
        if (p && e->jbutton.timestamp > p->opened && e->jbutton.button < p->nbtn)
            push_input(p, QBRT_PAD_BUTTON, p->btn_map[e->jbutton.button], e->jbutton.state == SDL_PRESSED ? 1.0f : 0.0f);
#endif
        break;
    }
}

#ifdef __SWITCH__
/* Opens SDL's Switch controllers as they are attached and closes them as
 * they are detached: its driver lists all 8 slots all the time. */
static void switch_scan(void) {
    for (int i = 0; i < SW_PADS; i++) {
        int on = qbrt_switch_pad_connected(i);
        if (on && !find(i))
            pad_open(i);
        else if (!on && find(i))
            pad_close(i);
    }
}
#endif

static void pads_init(void) {
    if (state)
        return;
    SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
    SDL_SetHint(SDL_HINT_JOYSTICK_HIDAPI, "0");
    SDL_SetHint(SDL_HINT_LINUX_DIGITAL_HATS, "1");
    SDL_SetHint(SDL_HINT_LINUX_HAT_DEADZONES, "0");
    SDL_SetHint(SDL_HINT_LINUX_JOYSTICK_DEADZONES, "0");
    SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
    /* Android's accelerometer is no controller (docs/adr/1072-*.md) */
    SDL_SetHint(SDL_HINT_ACCELEROMETER_AS_JOYSTICK, "0");
    SDL_SetMainReady();
    state = SDL_InitSubSystem(SDL_INIT_JOYSTICK) == 0 ? 1 : -1;
    /* the touch controls' pad, when they are on, before any SDL controller */
    qbrt_sdl2_touch_attach(push);
}

/* The next controller event after the headless backend's (program.c,
 * qbrt_plat_pad_poll); SDL's events are read when none is queued. */
void qbrt_sdl2_op_pad_poll(void *arg) {
    qbrt_sdl2_pad *p = arg;
    qbrt_pad_event *ev = p->ev;
    pads_init();
#ifdef __SWITCH__
    if (state == 1)
        switch_scan();
#endif
    if (!q_len && state == 1)
        qbrt_sdl2_pump_input();
    p->got = q_len != 0;
    if (!p->got)
        return;
    *ev = queue[q_head].ev;
    memcpy(cur_name, queue[q_head].name, sizeof cur_name);
    ev->name = cur_name;
    q_head = (q_head + 1) % q_cap;
    q_len--;
}

void qbrt_sdl2_pads_shutdown(void) {
    if (state != 1)
        return;
    while (npads)
        pad_free(pads[--npads]);
    SDL_QuitSubSystem(SDL_INIT_JOYSTICK);
    state = -1;
}
