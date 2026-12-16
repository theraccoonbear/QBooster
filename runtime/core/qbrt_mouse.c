/*
 * The mouse messages _MOUSEINPUT steps through, and _MOUSEBUTTON and
 * _MOUSEWHEEL, fed by the platform's mouse events through qbrt_input_pump
 * (docs/adr/1055-*.md). _MOUSEX and _MOUSEY, which need the display page,
 * are in runtime/gfx/qbrt_window.c.
 *
 * Ports of QB64-PE 4.5.0 internal/c/libqb.cpp: the mouse_message_queue (65536
 * messages), GLUT_MouseButton_Down,
 * GLUT_MouseButton_Up and GLUT_MOTION_FUNC (each move adds a message with
 * the movement and one without), func__mouseinput, func__mousebutton (2 and
 * 3 swapped, above 3 always 0) and func__mousewheel. freeglut reports each
 * X11 button by its number, the wheel as buttons 4 to 7 (win_mouse). The
 * same handlers add the mouse device's events for _DEVICEINPUT
 * (qbrt_input.c; win_mouse_device).
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License.
 */
#include "qbrt.h"

typedef struct {
    int32_t x, y, movementx, movementy;
    uint32_t buttons;
} mouse_message;

#define LAST_INDEX 65535
static mouse_message queue[LAST_INDEX + 1];
static int32_t current, last;

/* The slot for a new message after the last one. When the queue is full
 * that is the current message's slot: libqb then sets current to the same
 * slot, so the new message overwrites it and the queue reads as empty. */
static int32_t next_slot(void) {
    int32_t i = last + 1;
    if (i > LAST_INDEX)
        i = 0;
    return i;
}

static void add(int32_t x, int32_t y, int32_t mx, int32_t my, uint32_t buttons) {
    int32_t i = next_slot();
    queue[i].x = x;
    queue[i].y = y;
    queue[i].movementx = mx;
    queue[i].movementy = my;
    queue[i].buttons = buttons;
    last = i;
}

/* GLUT_MOTION_FUNC's axis value: the window pixel over the size of the
 * screen as last shown (x_monitor; x_offset is always 0), -1 to 1. */
static float device_axis(int32_t v, int32_t z) {
    float f = (float)v;
    if (f < 0)
        f = 0;
    if (f >= (float)z)
        f = (float)(z - 1);
    f = f / (float)(z - 1);
    f = (float)((double)f * 2.0);
    f = (float)((double)f - 1.0);
    return f;
}

void qbrt_mouse_move(int32_t x, int32_t y) {
    int32_t w, h;
    add(x, y, x - queue[last].x, y - queue[last].y, queue[last].buttons);
    add(x, y, 0, 0, queue[last].buttons);
    qbrt_screen_shown_size(&w, &h);
    qbrt_device_event_xy(2, device_axis(x, w), device_axis(y, h));
}

/* The device events: buttons 1 to 3 on the mouse device's buttons 1 to 3 (no
 * swap), a press of 4 or 5 a wheel 3 event of -1 or 1 then one of 0. */
void qbrt_mouse_button(int32_t button, int down, int32_t x, int32_t y) {
    uint32_t b = queue[last].buttons, bit;
    if (button < 1 || button > 32)
        return;
    bit = 1u << (button - 1);
    add(x, y, 0, 0, down ? b | bit : b & ~bit);
    if (button <= 3) {
        qbrt_device_event_button(2, button - 1, down);
    } else if (down && button <= 5) {
        qbrt_device_event_wheel(2, 2, button == 4 ? -1.0f : 1.0f);
        qbrt_device_event_wheel(2, 2, 0.0f);
    }
}

void qbrt_mouse_pos(int32_t *x, int32_t *y) {
    qbrt_input_pump();
    *x = queue[current].x;
    *y = queue[current].y;
}

int32_t qbrt_mouseinput(void) {
    qbrt_input_pump();
    if (current == last)
        return 0;
    current = current + 1 > LAST_INDEX ? 0 : current + 1;
    return -1;
}

int32_t qbrt_mousebutton(int32_t i) {
    if (i < 1) {
        qbrt_error(5);
        return 0;
    }
    if (i > 3)
        return 0;
    if (i == 2)
        i = 3;
    else if (i == 3)
        i = 2;
    qbrt_input_pump();
    return (queue[current].buttons & (1u << (i - 1))) ? -1 : 0;
}

int32_t qbrt_mousewheel(void) {
    uint32_t x;
    qbrt_input_pump();
    x = queue[current].buttons;
    if ((x & (8 + 16)) == (8 + 16))
        return 0;
    if (x & 8)
        return -1;
    if (x & 16)
        return 1;
    return 0;
}
