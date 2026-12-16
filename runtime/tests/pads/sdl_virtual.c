/* The sdl2 backend's joystick path (runtime/backends/sdl2/pads.c) with an
 * SDL virtual joystick: attach, buttons, axes, a hat as two axes, removal.
 * A virtual joystick has no evdev node, so this covers SDL's own numbering
 * (the path other systems take), not the translation to libstem's evdev
 * numbering. Expectations come from qb64pe's source (ADR-1056), not from
 * running qb64pe. Built and run by scripts/pad-test.sh with BACKEND=sdl2. */
#define SDL_MAIN_HANDLED
#include <SDL.h>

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
        printf("     _DEVICE$(%d) = \"%.*s\", want \"%s\"\n", (int)d, (int)s->len, s->chr, want);
    qbrt_tmp_cleanup();
    return ok;
}

void qbrt_program(void) {
    char want[300];
    SDL_Joystick *js;
    int idx, n = 0;

    CHECK(qbrt_devices() == 2);
    idx = SDL_JoystickAttachVirtual(SDL_JOYSTICK_TYPE_GAMECONTROLLER, 2, 3, 1);
    CHECK(idx >= 0);
    js = SDL_JoystickOpen(idx);
    CHECK(js != NULL);
    if (idx < 0 || !js) {
        printf("     %s\n", SDL_GetError());
        qbrt_system(1);
    }
    SDL_Delay(5);

    /* onDeviceAttached: the next device number; two axes and the hat's two. */
    CHECK(qbrt_devices() == 3);
    snprintf(want, sizeof want, "[CONTROLLER][[NAME][%s]][BUTTON][AXIS]", SDL_JoystickName(js));
    CHECK(name_is(3, want));
    CHECK(qbrt_lastbutton(3, 1) == 3);
    CHECK(qbrt_lastaxis(3, 1) == 4);
    CHECK(qbrt_deviceinput(0, 0) == 0);

    SDL_Delay(5);
    SDL_JoystickSetVirtualButton(js, 1, SDL_PRESSED);
    SDL_JoystickSetVirtualAxis(js, 1, 32767);
    SDL_JoystickSetVirtualHat(js, 0, SDL_HAT_LEFT | SDL_HAT_DOWN);
    while (qbrt_deviceinput(0, 0) == 3)
        n++;
    /* One event per changed value (onButtonDown, onAxisMoved). */
    if (n != 4)
        printf("     %d events\n", n);
    CHECK(n == 4);
    CHECK(qbrt_deviceinput(3, 1) == 0);
    CHECK(qbrt_button(2, 1) == -1);
    CHECK(qbrt_button(1, 1) == 0);
    CHECK(qbrt_axis(2, 1) == 1.0f);
    CHECK(qbrt_axis(1, 1) == 0.0f);
    CHECK(qbrt_axis(3, 1) == -1.0f);
    CHECK(qbrt_axis(4, 1) == 1.0f);

    SDL_Delay(5);
    SDL_JoystickSetVirtualButton(js, 1, SDL_RELEASED);
    SDL_JoystickSetVirtualHat(js, 0, SDL_HAT_LEFT);
    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_deviceinput(0, 0) == 3);
    CHECK(qbrt_deviceinput(0, 0) == 0);
    CHECK(qbrt_deviceinput(3, 1) == 0);
    CHECK(qbrt_button(2, 1) == 0);
    CHECK(qbrt_axis(3, 1) == -1.0f);
    CHECK(qbrt_axis(4, 1) == 0.0f);

    /* onDeviceRemoved: same number, renamed. */
    SDL_JoystickClose(js);
    SDL_JoystickDetachVirtual(idx);
    SDL_Delay(5);
    CHECK(qbrt_devices() == 3);
    strcat(want, "[DISCONNECTED]");
    CHECK(name_is(3, want));

    printf("%s\n", failed ? "sdl_virtual: FAILED" : "sdl_virtual: all passed");
    qbrt_system(failed);
}
