/* The window's size in the sdl2 backend (runtime/backends/sdl2/sdl2.c, docs/adr/1701-*.md)
 * where no case can show it: a full event queue, a window manager that insists on
 * a size of its own, whether the window can be resized, and the enlarged window of
 * $RESIZE:STRETCH, which qb64pe does not have. SDL's dummy driver gives a window every
 * size it is told; this file's SDL_SetWindowSize stands in for a window manager that
 * does not, that rounds sizes down, or that applies them late. user() is SDL's own
 * call, as if the window's user had done it. Each part is a process of its own, with a
 * new window; a few run at a time, and their lines come in a fixed order. Needs a shared libSDL2, which the dev image has. Built and run by
 * scripts/window-text-test.sh. */
#define _GNU_SOURCE
#define SDL_MAIN_HANDLED
#include <SDL.h>
#include <dlfcn.h>

#include "qbrt.h"
#include "qbrt_gfx.h"
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static int failed, sizes_set, resizable_set;
static int insist_w, insist_h; /* the size the window manager wants, 0: any */
static int flips, flip_due;    /* 1: it lets the window have the size set for a moment */
static Uint32 flip_ms, flip_at; /* and takes it back after this long */
static int wander;             /* and then another one, smaller by this each time */
static int cell = 1;           /* it gives whole multiples of this */
static int late;               /* it gives a size this many ms after it is set */
static struct {
    int w, h;
    Uint32 due;
} waiting[16];
static int n_waiting;
static char self[4096]; /* this program */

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
    if (late) {
        if (n_waiting < 16) {
            waiting[n_waiting].w = x;
            waiting[n_waiting].h = y;
            waiting[n_waiting++].due = SDL_GetTicks() + (Uint32)late;
        }
        return;
    }
    x = x < cell ? cell : x / cell * cell;
    y = y < cell ? cell : y / cell * cell;
    if (!insist_w || flips)
        user(x, y);
    if (flips) {
        flip_due = 1;
        flip_at = SDL_GetTicks() + flip_ms;
    } else if (insist_w)
        user(insist_w, insist_h);
}

/* the moment is over when the backend has seen the size set */
int SDLCALL SDL_PollEvent(SDL_Event *e) {
    int (*f)(SDL_Event *);
    *(void **)&f = real("SDL_PollEvent");
    if (n_waiting && SDL_TICKS_PASSED(SDL_GetTicks(), waiting[0].due)) {
        user(waiting[0].w, waiting[0].h);
        memmove(waiting, waiting + 1, (size_t)--n_waiting * sizeof waiting[0]);
    }
    if (f(e))
        return 1;
    if (!flip_due || !SDL_TICKS_PASSED(SDL_GetTicks(), flip_at))
        return 0;
    flip_due = 0;
    user(insist_w, insist_h);
    insist_w -= wander;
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

static void stretch(int w, int h) {
    qbrt_resize(QBRT_RESIZE_STRETCH);
    screen(w, h);
    wait_ms(40);
}

static void full_screen(int on) {
    qbrt_fullscreen(on ? 2 : 1, 0);
    wait_ms(40);
}

static void sizes_between(int line, const char *what, int low, int high) {
    int ok = sizes_set >= low && sizes_set <= high;
    printf("%s %d: %s: %d sizes set, want %d to %d\n", ok ? "ok  " : "FAIL", line, what, sizes_set, low, high);
    if (!ok)
        failed = 1;
}
#define SIZES(what, low, high) sizes_between(__LINE__, what, low, high)

/* the enlarged window of a $RESIZE:STRETCH program, on a display of 1024x768 */
static void part_full_screen(void) {
    stretch(160, 120);
    BOTH("160x120 opens", 640, 480);
    full_screen(1);
    BOTH("full screen", 1024, 768);
    full_screen(0);
    BOTH("back, untouched", 640, 480);
    user(800, 600);
    wait_ms(40);
    full_screen(1);
    full_screen(0);
    BOTH("back, after the user's 800x600", 800, 600);
    full_screen(1);
    full_screen(0);
    BOTH("and once more", 800, 600);
    user(320, 240);
    wait_ms(40);
    BOTH("the user's 320x240", 320, 240);
    full_screen(1);
    full_screen(0);
    BOTH("back, after the user's 320x240", 640, 480);
    user(880, 660);
    wait_ms(40);
    full_screen(1);
    screen(320, 200);
    wait_ms(40);
    full_screen(0);
    BOTH("back to a screen of another shape", 880, 550);
}

static void part_full_screen_late(void) {
    stretch(160, 120);
    full_screen(1);
    full_screen(0);
    user(1024, 768);
    wait_ms(100);
    user(640, 480);
    wait_ms(40);
    BOTH("back, the display's size comes late", 640, 480);
    full_screen(1);
    full_screen(0);
    BOTH("back again", 640, 480);
    late = 150;
    full_screen(1);
    full_screen(0);
    wait_ms(600);
    full_screen(1);
    full_screen(0);
    wait_ms(600);
    BOTH("back, each size applied late", 640, 480);
}

static void part_full_screen_first(void) {
    qbrt_resize(QBRT_RESIZE_STRETCH);
    screen(500, 300);
    full_screen(1);
    full_screen(0);
    BOTH("500x300 that opened in full screen", 500, 300);
}

static void part_screens(void) {
    stretch(160, 120);
    screen(800, 500);
    wait_ms(40);
    BOTH("SCREEN 800x500, too large to enlarge", 800, 500);
    screen(80, 60);
    wait_ms(40);
    BOTH("SCREEN 80x60", 720, 540);
    screen(320, 200);
    wait_ms(40);
    BOTH("SCREEN 320x200", 640, 400);
    user(800, 500);
    wait_ms(40);
    screen(160, 120);
    wait_ms(40);
    BOTH("SCREEN 160x120 in a window of the last one's shape", 640, 480);
}

static void part_end(void) {
    stretch(160, 120);
    full_screen(1);
    qbrt_resize_set(1, 0);
    full_screen(0);
    BOTH("the scaling ended in full screen", 160, 120);
}

/* Super-Spaceguy-Shooter: $RESIZE:STRETCH and a screen of 320x240 */
static void part_game(void) {
    int i;
    stretch(320, 240);
    BOTH("320x240 opens", 640, 480);
    for (i = 0; i < 2; i++) {
        full_screen(1);
        BOTH("full screen", 1024, 768);
        full_screen(0);
        BOTH("back", 640, 480);
    }
    user(900, 600);
    wait_ms(40);
    BOTH("the user's 900x600 gets the shape", 900, 675);
    full_screen(1);
    full_screen(0);
    BOTH("back to it", 900, 675);
}

static void part_late(void) {
    late = 150;
    stretch(160, 120);
    wait_ms(600);
    BOTH("160x120, sizes applied late", 640, 480);
    screen(200, 100);
    wait_ms(600);
    BOTH("SCREEN 200x100", 600, 300);
    screen(160, 100);
    wait_ms(50);
    screen(80, 60);
    wait_ms(50);
    screen(160, 120);
    wait_ms(900);
    BOTH("three SCREENs in 100 ms", 640, 480);
    user(800, 600);
    wait_ms(600);
    BOTH("the user's 800x600", 800, 600);
}

/* an edge dragged faster than INSIST_MS: the window has the screen's shape in the end */
static void part_drag(void) {
    int i, x, y;
    stretch(160, 120);
    sizes_set = 0;
    for (i = 0; i < 10; i++) {
        user(700 + 10 * i, 480);
        wait_ms(40);
    }
    wait_ms(1000);
    SIZES("while an edge is dragged", 1, 11);
    SDL_GetWindowSize(window(), &x, &y);
    CHECK("the shape at the end of it", abs(x * 3 - y * 4) <= 4, x >= 640, 1, 1);
    CHECK("read", qbrt_resizewidth(), qbrt_resizeheight(), x, y);
}

/* a window manager that answers each size set with a smaller one than the last */
static void part_wander(void) {
    int x, y;
    stretch(160, 120);
    wait_ms(300);
    insist_w = 800;
    insist_h = 480;
    flips = 1;
    wander = 7;
    sizes_set = 0;
    user(810, 480);
    wait_ms(2500);
    SIZES("against one that gives ever smaller sizes", 1, 20);
    SDL_GetWindowSize(window(), &x, &y);
    CHECK("the size it ends with is no small one", x > 600 && y > 400, 0, 1, 0);
    CHECK("read", qbrt_resizewidth(), qbrt_resizeheight(), x, y);
}

/* a window manager that takes each size set back after 300 ms */
static void part_slow(void) {
    qbrt_resize(QBRT_RESIZE_OFF);
    screen(150, 100);
    wait_ms(40);
    insist_w = 480;
    insist_h = 360;
    flips = 1;
    flip_ms = 300;
    sizes_set = 0;
    user(480, 360);
    wait_ms(5000);
    SIZES("against one that is slow to take a size back", 2, 14);
    sizes_set = 0;
    wait_ms(1500);
    SIZES("after that", 0, 0);
    BOTH("the size it goes back to slowly", 480, 360);
}

/* whole cells only: the window keeps about the size that the user gave it */
static void part_cells(int c, int w, int h, int user_w, int user_h) {
    int x, y, ok;
    char what[80];
    stretch(w, h);
    wait_ms(500);
    cell = c;
    sizes_set = 0;
    user(user_w / c * c, user_h / c * c);
    wait_ms(1000);
    snprintf(what, sizeof what, "%dx%d to %dx%d in cells of %d", w, h, user_w, user_h, c);
    SIZES(what, 1, 3);
    SDL_GetWindowSize(window(), &x, &y);
    ok = (abs(x - user_w) <= 2 * c || abs(y - user_h) <= 2 * c) && abs(x * h - y * w) <= 2 * c * (w > h ? w : h);
    printf("%s %d: %s: ends at %dx%d\n", ok ? "ok  " : "FAIL", __LINE__, what, x, y);
    if (!ok)
        failed = 1;
    CHECK("read", qbrt_resizewidth(), qbrt_resizeheight(), x, y);
}

static void part_rules(void) {
    SDL_Rect d;
    int i, k;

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
    wait_ms(1000);
    SIZES("against a refusal", 1, 3);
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
    wait_ms(1500);
    SIZES("against one that flips", 2, 12);
    BOTH("the size it goes back to", 480, 360);
    flips = 0;

    /* with STRETCH, whose correction can come out different each time */
    qbrt_resize_set(1, 1);
    sizes_set = 0;
    wait_ms(1000);
    SIZES("against a refusal of the shape", 1, 3);
    BOTH("STRETCH in a window that cannot get the shape", 480, 360);
    CHECK("its scaled size", qbrt_scaledwidth(), qbrt_scaledheight(), 480, 360);

    /* with ON the program reads the size that the window really has, after its own SCREEN too */
    qbrt_resize_set(1, 0);
    sizes_set = 0;
    screen(200, 150);
    wait_ms(1000);
    BOTH("a SCREEN whose size is refused", 480, 360);
    SIZES("against the refusal of a SCREEN", 1, 3);
    screen(240, 150);
    wait_ms(1000);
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
}

/* the longest first, so that none is left to run alone at the end */
static const struct {
    const char *name;
    void (*run)(void);
} parts[] = {{"rules", part_rules},
             {"slow", part_slow},
             {"late", part_late},
             {"wander", part_wander},
             {"full screen, late", part_full_screen_late},
             {"drag", part_drag},
             {"full screen", part_full_screen},
             {"full screen first", part_full_screen_first},
             {"screens", part_screens},
             {"end", part_end},
             {"game", part_game}};
#define PARTS (int)(sizeof parts / sizeof parts[0])
static const int cells[4] = {2, 4, 8, 10};
static const int shapes[5][4] = {
    {331, 207, 900, 511}, {331, 207, 500, 700}, {320, 240, 901, 501}, {160, 100, 333, 555}, {427, 240, 611, 611}};
#define ALL (PARTS + 20)
#define AT_ONCE 6
#define PART_LIMIT "25" /* seconds */
#define PART_PASSED 42  /* no status that a part which ends early has */

static void run_part(int n) {
    setvbuf(stdout, NULL, _IOLBF, 0); /* a part that crashes keeps its lines */
    qbrt_gfx_startup(1, 0, 1);
    if (n < PARTS) {
        parts[n].run();
    } else {
        const int *s = shapes[(n - PARTS) / 4];
        part_cells(cells[(n - PARTS) % 4], s[0], s[1], s[2], s[3]);
    }
    fflush(stdout);
    qbrt_system(failed ? 1 : PART_PASSED);
}

static pid_t start_part(int n, FILE *out) {
    char number[12];
    pid_t pid;
    fflush(stdout);
    pid = fork();
    if (pid)
        return pid;
    snprintf(number, sizeof number, "%d", n);
    setenv("SDL_RESIZE_PART", number, 1);
    dup2(fileno(out), 1);
    dup2(fileno(out), 2);
    execlp("timeout", "timeout", "-k", "2", PART_LIMIT, self, (char *)NULL);
    _exit(127);
}

static void show_part(int n, FILE *out, int status) {
    int c;
    rewind(out);
    while ((c = getc(out)) != EOF)
        putchar(c);
    fclose(out);
    if (WIFEXITED(status) && WEXITSTATUS(status) == PART_PASSED)
        return;
    failed = 1;
    printf("FAIL part ");
    if (n < PARTS)
        printf("%s", parts[n].name);
    else
        printf("cells %d, shape %d", cells[(n - PARTS) % 4], (n - PARTS) / 4);
    if (WIFEXITED(status) && WEXITSTATUS(status) == 124)
        printf(": not done after " PART_LIMIT " s\n");
    else
        printf(": status %d\n", WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status));
}

void qbrt_program(void) {
    const char *part = getenv("SDL_RESIZE_PART");
    static pid_t pid[ALL];
    static FILE *out[ALL];
    static int status[ALL], done[ALL];
    int n, started = 0, running = 0, shown = 0;
    ssize_t len;
    if (part)
        run_part(atoi(part));
    len = readlink("/proc/self/exe", self, sizeof self - 1);
    if (len < 0)
        exit(1);
    self[len] = 0;
    while (shown < ALL) {
        while (running < AT_ONCE && started < ALL) {
            out[started] = tmpfile();
            if (!out[started] || (pid[started] = start_part(started, out[started])) < 0) {
                printf("FAIL part %d cannot start\n", started);
                exit(1);
            }
            started++;
            running++;
        }
        {
            int st;
            pid_t p = wait(&st);
            if (p < 0)
                exit(1);
            for (n = 0; n < started; n++)
                if (pid[n] == p && !done[n]) {
                    status[n] = st;
                    done[n] = 1;
                    running--;
                }
        }
        for (; shown < started && done[shown]; shown++)
            show_part(shown, out[shown], status[shown]);
    }
    printf("%s\n", failed ? "sdl_resize: FAILED" : "sdl_resize: all passed");
    qbrt_system(failed);
}
