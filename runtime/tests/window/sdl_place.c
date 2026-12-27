/* _SCREENMOVE in the sdl2 backend (runtime/backends/sdl2/sdl2.c, docs/adr/1700-*.md)
 * where scripts/window-text-test.sh cannot compare it with qb64pe's window:
 * around a frame, which needs a window manager, and in full screen. SDL's dummy
 * driver keeps a window's place as it is told; the frame is this file's
 * SDL_GetWindowBordersSize, which stands in for SDL's. In full screen SDL keeps
 * a new place without showing it, and the dummy driver does not return to it, so
 * the moves that reach SDL are counted on the way to its SDL_SetWindowPosition.
 * Both need a shared libSDL2, which the dev image has. Expectations come from
 * libqb's sub__screenmove and freeglut's window placement, not from running
 * qb64pe. Built and run by scripts/window-text-test.sh. */
#define _GNU_SOURCE
#define SDL_MAIN_HANDLED
#include <SDL.h>
#include <dlfcn.h>

#include "qbrt.h"
#include "qbrt_gfx.h"

#include <stdio.h>
#include <stdlib.h>

#define LEFT 4
#define TOP 30

static int failed, moves;

void SDLCALL SDL_SetWindowPosition(SDL_Window *w, int x, int y) {
    void (*real)(SDL_Window *, int, int);
    *(void **)&real = dlsym(RTLD_NEXT, "SDL_SetWindowPosition");
    if (!real) {
        printf("FAIL no shared SDL_SetWindowPosition\n");
        exit(1);
    }
    moves++;
    real(w, x, y);
}

int SDLCALL SDL_GetWindowBordersSize(SDL_Window *w, int *top, int *left, int *bottom, int *right) {
    (void)w;
    if (top)
        *top = TOP;
    if (left)
        *left = LEFT;
    if (bottom)
        *bottom = LEFT;
    if (right)
        *right = LEFT;
    return 0;
}

static void at(int line, const char *what, int want_x, int want_y) {
    int x = -9999, y = -9999;
    SDL_GetWindowPosition(SDL_GetWindowFromID(1), &x, &y);
    printf("%s %d: %s: %d,%d", x == want_x && y == want_y ? "ok  " : "FAIL", line, what, x, y);
    if (x != want_x || y != want_y) {
        printf(", want %d,%d", want_x, want_y);
        failed = 1;
    }
    printf("\n");
}
#define AT(what, x, y) at(__LINE__, what, x, y)

static void full(int line, int want) {
    int is = (SDL_GetWindowFlags(SDL_GetWindowFromID(1)) & SDL_WINDOW_FULLSCREEN_DESKTOP) == SDL_WINDOW_FULLSCREEN_DESKTOP;
    printf("%s %d: full screen %d\n", is == want ? "ok  " : "FAIL", line, is);
    if (is != want)
        failed = 1;
}

void qbrt_program(void) {
    SDL_Rect d;
    int before;
    qbrt_gfx_startup(1, 0, 1);
    qbrt_screen(qbrt_newimage(64, 48, 32, 1), 0, 0, 0, 0, 1);

    qbrt_screenmove(0, 0, 2);
    qbrt_display();
    AT("0, 0 before the window opens", LEFT, TOP);
    qbrt_screenmove(100, 80, 2);
    AT("100, 80", 100 + LEFT, 80 + TOP);
    qbrt_screenmove(0, 0, 2);
    AT("0, 0", LEFT, TOP);
    SDL_GetDisplayBounds(0, &d);
    qbrt_screenmove(0, 0, 1);
    AT("_MIDDLE", d.x + (d.w - 64) / 2, d.y + (d.h - 48) / 2);

    qbrt_screenmove(100, 80, 2);
    qbrt_fullscreen(2, 0);
    qbrt_display();
    full(__LINE__, 1);
    before = moves;
    qbrt_screenmove(200, 150, 2);
    qbrt_screenmove(0, 0, 1);
    printf("%s %d: moves in full screen: %d\n", moves == before ? "ok  " : "FAIL", __LINE__, moves - before);
    if (moves != before || !before)
        failed = 1;
    qbrt_fullscreen(1, 0);
    qbrt_display();
    full(__LINE__, 0);
    AT("200, 150 in full screen, then out of it", 100 + LEFT, 80 + TOP);

    printf("%s\n", failed ? "sdl_place: FAILED" : "sdl_place: all passed");
    qbrt_system(failed);
}
