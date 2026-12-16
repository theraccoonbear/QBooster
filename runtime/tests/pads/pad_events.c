/* Game controller events through the device table (qbrt_input.c) and the
 * headless backend's QBRT_PADS script (pad_events.pads).
 *
 * NOT oracle-checked: qb64pe cannot be run with a controller attached in
 * the dev image, so each expectation below is read from qb64pe 4.5.0's
 * source and names the function it comes from (libqb.cpp: setupDevice,
 * createDeviceEvent, func__deviceinput, func__button, func__buttonchange,
 * func__axis, func__device, func__lastbutton, func__lastaxis;
 * game_controller.cpp: onDeviceAttached, onDeviceRemoved, onButtonDown,
 * onAxisMoved). The no-controller behaviour is blessed
 * (conformance/input_devices.bas, input_range.bas, input_select.bas).
 * Run by scripts/pad-test.sh. */
#include "qbrt.h"

#include <stdio.h>
#include <string.h>

static int failed;

static void check(int ok, int line, const char *what) {
    printf("%s %d: %s\n", ok ? "ok  " : "FAIL", line, what);
    if (!ok)
        failed = 1;
}
#define CHECK(c) check((c), __LINE__, #c)

static int name_is(int32_t d, const char *want) {
    qbrt_str *s = qbrt_device(d, 1);
    int ok = s->len == (int32_t)strlen(want) && !memcmp(s->chr, want, (size_t)s->len);
    if (!ok)
        printf("     _DEVICE$(%d) = \"%.*s\"\n", (int)d, (int)s->len, s->chr);
    qbrt_tmp_cleanup();
    return ok;
}

/* An error 5 was raised since the last call; clears it. */
static int error5(void) {
    int e = qbrt_new_error == 5;
    qbrt_new_error = 0;
    return e;
}

static void next_phase(void) {
    for (int i = 0; i < 100; i++)
        qbrt_devices();
}

#define XPAD "[CONTROLLER][[NAME][Microsoft X-Box 360 pad]][BUTTON][AXIS]"

void qbrt_program(void) {
    /* onDeviceAttached: device 3, its name, counts from the device. */
    CHECK(qbrt_devices() == 3);
    CHECK(name_is(3, XPAD));
    CHECK(qbrt_lastbutton(3, 1) == 11);
    CHECK(qbrt_lastaxis(3, 1) == 8);
    CHECK(qbrt_lastwheel(3, 1) == 0);

    /* A keyboard event made now is newer than the controller's three. */
    qbrt_device_event_button(1, 30, 1);

    /* func__deviceinput without an argument: oldest event first, returns
     * the device number; func__button / func__buttonchange read event 1
     * against event 0 (createDeviceEvent copies the newest event). */
    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_button(1, 1) == -1);
    CHECK(qbrt_button(0, 0) == -1);
    CHECK(qbrt_buttonchange(1, 1) == -1);
    CHECK(qbrt_button(2, 1) == 0);
    CHECK(qbrt_axis(8, 1) == 0.0f);
    CHECK(qbrt_lastbutton(0, 0) == 11);
    CHECK(name_is(3, XPAD));

    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_axis(8, 1) == -1.0f);
    CHECK(qbrt_button(1, 1) == -1);
    CHECK(qbrt_buttonchange(1, 1) == 0);

    /* onAxisMoved clamps to -1..1. */
    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_axis(1, 1) == 1.0f);
    CHECK(qbrt_axis(8, 1) == -1.0f);
    CHECK(qbrt_axis(9, 1) == 0.0f && error5());
    CHECK(qbrt_button(12, 1) == 0 && error5());

    CHECK(qbrt_deviceinput(0, 0) == 1);
    CHECK(qbrt_button(31, 1) == -1);
    CHECK(qbrt_deviceinput(0, 0) == 0);
    CHECK(qbrt_button(1, 1) == 0 && error5());

    next_phase();
    /* func__deviceinput with a device: -1 when it had an event, else 0;
     * either way the device is selected. */
    CHECK(qbrt_deviceinput(2, 1) == 0);
    CHECK(qbrt_lastbutton(0, 0) == 3);
    CHECK(qbrt_deviceinput(3, 1) == -1);
    CHECK(qbrt_button(9, 1) == -1);
    CHECK(qbrt_buttonchange(9, 1) == -1);
    CHECK(qbrt_button(1, 1) == -1);
    CHECK(qbrt_deviceinput(3, 1) == 0);
    CHECK(qbrt_lastaxis(0, 0) == 8);

    next_phase();
    /* onDeviceRemoved: the slot stays and is renamed; input from the
     * removed controller is dropped. */
    CHECK(qbrt_devices() == 3);
    CHECK(name_is(3, XPAD "[DISCONNECTED]"));
    CHECK(qbrt_deviceinput(0, 0) == 0);

    next_phase();
    /* onDeviceAttached: a new controller gets the next number, [BUTTON]
     * only with buttons; one with the vendor, product and counts of a
     * disconnected one takes its slot back. */
    CHECK(qbrt_devices() == 4);
    CHECK(name_is(4, "[CONTROLLER][[NAME][Stick]][AXIS]"));
    CHECK(qbrt_lastbutton(4, 1) == 0);
    CHECK(name_is(3, XPAD));
    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_button(2, 1) == -1);
    CHECK(qbrt_button(9, 1) == -1);

    /* createDeviceEvent: with 1024 slots full the oldest slot is dropped,
     * so of 2000 events the last 1022 stay queued, after a previous and a
     * current event made of the two before them. */
    for (int i = 1; i <= 2000; i++)
        qbrt_device_event_axis(2, 0, (float)i);
    {
        int n = 0;
        float first = 0;
        while (qbrt_deviceinput(0, 0) == 2) {
            if (n++ == 0)
                first = qbrt_axis(1, 1);
        }
        CHECK(n == 1022);
        CHECK(first == 979.0f);
        CHECK(qbrt_deviceinput(2, 1) == 0);
        CHECK(qbrt_axis(1, 1) == 2000.0f);
    }

    /* Out of range: error 5 (func__device, func__lastbutton). */
    CHECK(name_is(5, "") && error5());
    CHECK(qbrt_lastbutton(0, 1) == 0 && error5());

    printf("%s\n", failed ? "pad_events: FAILED" : "pad_events: all passed");
    qbrt_system(failed);
}
