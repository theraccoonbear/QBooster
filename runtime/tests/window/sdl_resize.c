/* The window's size in the sdl2 backend (runtime/backends/sdl2/sdl2.c, docs/adr/1701-*.md)
 * where no case can show it: a full event queue, a window manager that insists on
 * a size of its own, whether the window can be resized, and the enlarged window of
 * $RESIZE:STRETCH, which qb64pe does not have. SDL's dummy driver gives a window every
 * size it is told; this file's SDL_SetWindowSize stands in for a window manager that
 * does not. user() is SDL's own call, as if the window's user had done it. Needs a
 * shared libSDL2, which the dev image has. Built and run by scripts/window-text-test.sh. */
#define _GNU_SOURCE
#define SDL_MAIN_HANDLED
#include <SDL.h>
#include <dlfcn.h>

#include "qbrt.h"
#include "qbrt_gfx.h"
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>

static int failed, sizes_set, resizable_set;
static int insist_w, insist_h; /* the size the window manager wants, 0: any */
static int flips, flip_due;    /* 1: it lets the window have the size set for a moment */

static void *real(const char *name) {
    void *f = dlsym(RTLD_NEXT, name);
    if (!f) {
        printf("FAIL no shared %s\n", name);
        exit(1);
    }
    return f;
}

static SDL_Window *window(void) {
    return SDL_GetWindowFromID(1);
}

static void user(int w, int h) {
    void (*f)(SDL_Window *, int, int);
    *(void **)&f = real("SDL_SetWindowSize");
    f(window(), w, h);
}

void SDLCALL SDL_SetWindowSize(SDL_Window *w, int x, int y) {
    (void)w;
    sizes_set++;
    if (!insist_w || flips)
        user(x, y);
    if (flips)
        flip_due = 1;
    else if (insist_w)
        user(insist_w, insist_h);
}

/* the moment is over when the backend has seen the size set */
int SDLCALL SDL_PollEvent(SDL_Event *e) {
    int (*f)(SDL_Event *);
    *(void **)&f = real("SDL_PollEvent");
    if (f(e))
        return 1;
    if (!flip_due)
        return 0;
    flip_due = 0;
    user(insist_w, insist_h);
    return f(e);
}

void SDLCALL SDL_SetWindowResizable(SDL_Window *w, SDL_bool on) {
    void (*f)(SDL_Window *, SDL_bool);
    *(void **)&f = real("SDL_SetWindowResizable");
    resizable_set = on ? 1 : 0;
    f(w, on);
}

static void check(int line, const char *what, int a, int b, int want_a, int want_b) {
    int ok = a == want_a && b == want_b;
    printf("%s %d: %s: %d %d", ok ? "ok  " : "FAIL", line, what, a, b);
    if (!ok) {
        printf(", want %d %d", want_a, want_b);
        failed = 1;
    }
    printf("\n");
}
#define CHECK(what, a, b, want_a, want_b) check(__LINE__, what, a, b, want_a, want_b)

static void real_size(int line, const char *what, int w, int h) {
    int x = 0, y = 0;
    SDL_GetWindowSize(window(), &x, &y);
    check(line, what, x, y, w, h);
}
#define REAL(what, w, h) real_size(__LINE__, what, w, h)
/* what the program reads, and the real window */
#define BOTH(what, w, h) (CHECK(what ", read", qbrt_resizewidth(), qbrt_resizeheight(), w, h), REAL(what ", window", w, h))

static void screen(int w, int h) {
    qbrt_screen(qbrt_newimage(w, h, 32, 1), 0, 0, 0, 0, 1);
}

static void wait_ms(int ms) {
    qbrt_wait_ns((uint64_t)ms * 1000000u);
}

void qbrt_program(void) {
    SDL_Rect d;
    int i, k;
    qbrt_gfx_startup(1, 0, 1);

    /* $RESIZE:STRETCH: opened enlarged, and the program reads the real size */
    qbrt_resize(QBRT_RESIZE_STRETCH);
    screen(150, 100);
    wait_ms(40);
    SDL_GetDisplayUsableBounds(0, &d);
    k = d.w * 3 / 4 / 150 < d.h * 3 / 4 / 100 ? d.w * 3 / 4 / 150 : d.h * 3 / 4 / 100;
    CHECK("enlarged more than once", k > 1, 0, 1, 0);
    BOTH("STRETCH opens enlarged", 150 * k, 100 * k);
    CHECK("its scaled size", qbrt_scaledwidth(), qbrt_scaledheight(), 150 * k, 100 * k);
    i = qbrt_resize_get();
    CHECK("one event", i, qbrt_resize_get(), -1, 0);
    qbrt_resize_set(1, 0);
    wait_ms(40);
    BOTH("_RESIZE ON ends the scaling and the enlarged size", 150, 100);
    CHECK("the scaled size", qbrt_scaledwidth(), qbrt_scaledheight(), 150, 100);

    /* in a window its user has resized the same statement leaves the size */
    qbrt_resize_set(1, 1);
    user(450, 300);
    wait_ms(40);
    qbrt_resize_set(1, 0);
    wait_ms(40);
    BOTH("_RESIZE ON keeps the user's size", 450, 300);

    /* whether the window can be resized */
    resizable_set = -1;
    qbrt_resize_set(2, 0);
    CHECK("_RESIZE OFF: can be resized", resizable_set, 0, 0, 0);
    BOTH("_RESIZE OFF", 150, 100);
    resizable_set = -1;
    qbrt_resize_set(1, 0);
    CHECK("_RESIZE ON: can be resized", resizable_set, 0, 1, 0);

    /* the program's own sizes are not reported as the user's */
    qbrt_resize_get();
    wait_ms(40);
    CHECK("no event of its own", qbrt_resize_get(), 0, 0, 0);

    /* more events than the queue holds, then a size */
    for (i = 0; i < 1500; i++) {
        SDL_Event e;
        SDL_zero(e);
        e.type = i % 2 ? SDL_KEYUP : SDL_KEYDOWN;
        e.key.keysym.scancode = SDL_SCANCODE_A;
        SDL_PushEvent(&e);
    }
    user(300, 220);
    SDL_PumpEvents();
    {
        qbrt_input_event ev;
        int w = 0, h = 0, n = 0, got = 0;
        while (qbrt_plat_poll_input(&ev)) {
            n++;
            if (ev.type == QBRT_EV_RESIZE) {
                got++;
                w = ev.x;
                h = ev.y;
                qbrt_window_resized(w, h, ev.value);
            }
        }
        CHECK("events fetched, more than 1000", n > 1000, 0, 1, 0);
        CHECK("sizes after a full queue", got, 0, 1, 0);
        CHECK("the size after a full queue", w, h, 300, 220);
    }
    BOTH("after a full queue", 300, 220);

    /* while off, a program that reads nothing: the window goes back */
    qbrt_resize_set(2, 0);
    wait_ms(40);
    user(500, 300);
    wait_ms(40);
    REAL("back to the screen's size with no read", 150, 100);

    /* a window manager that refuses every size but its own */
    insist_w = 500;
    insist_h = 320;
    sizes_set = 0;
    user(500, 320);
    wait_ms(200);
    CHECK("sizes set against a refusal", sizes_set, 0, 1, 0);
    BOTH("the size it insists on", 500, 320);

    /* one that lets the window have the size for a moment */
    insist_w = 0;
    qbrt_resize_set(1, 0);
    wait_ms(40);
    qbrt_resize_set(2, 0);
    wait_ms(40);
    BOTH("off, before the insisting one", 150, 100);
    insist_w = 480;
    insist_h = 360;
    flips = 1;
    sizes_set = 0;
    user(480, 360);
    wait_ms(400);
    printf("%s %d: sizes set against one that flips: %d, want 2 to 4\n", sizes_set >= 2 && sizes_set <= 4 ? "ok  " : "FAIL", __LINE__, sizes_set);
    if (sizes_set < 2 || sizes_set > 4)
        failed = 1;
    BOTH("the size it goes back to", 480, 360);
    flips = 0;

    /* with STRETCH, whose correction can come out different each time */
    qbrt_resize_set(1, 1);
    sizes_set = 0;
    wait_ms(200);
    printf("%s %d: sizes set against a refusal of the shape: %d, want 1 to 3\n", sizes_set >= 1 && sizes_set <= 3 ? "ok  " : "FAIL", __LINE__, sizes_set);
    if (sizes_set < 1 || sizes_set > 3)
        failed = 1;

    BOTH("STRETCH in a window that cannot get the shape", 480, 360);
    CHECK("its scaled size", qbrt_scaledwidth(), qbrt_scaledheight(), 480, 360);

    /* with ON the program reads the size that the window really has, after its own SCREEN too */
    qbrt_resize_set(1, 0);
    sizes_set = 0;
    screen(200, 150);
    wait_ms(40);
    BOTH("a SCREEN whose size is refused", 480, 360);
    CHECK("sizes set for it", sizes_set, 0, 1, 0);
    screen(240, 150);
    wait_ms(40);
    BOTH("another SCREEN whose size is refused", 480, 360);

    /* the same resize by the user again and again, each undone */
    insist_w = 0;
    qbrt_resize_set(2, 0);
    wait_ms(40);
    for (i = 0; i < 6; i++) {
        user(400, 400);
        wait_ms(300);
        REAL("undone again", 240, 150);
    }

    printf("%s\n", failed ? "sdl_resize: FAILED" : "sdl_resize: all passed");
    qbrt_system(failed);
}
