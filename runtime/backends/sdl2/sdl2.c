/*
 * sdl2 backend: the headless backend with an SDL2 window over it
 * (docs/adr/1054-*.md, layer.h).
 *
 * The window opens at the first frame it shows, so a $CONSOLE:ONLY program,
 * a $SCREENHIDE program before _SCREENSHOW and a program that never shows a
 * 32-bit screen never touch the video system. Frames come from _DISPLAY and,
 * while _AUTODISPLAY is on, from the display page whenever events are read
 * (at most every 16 ms). Each _DISPLAY frame is also handed to the headless
 * backend, so QBRT_FRAME_DIR and the rest of its options work as they do
 * there; program output never depends on the window.
 *
 * Events are read at each frame, at _EXIT, during sleeps (_DELAY, _LIMIT)
 * and when the clock is read (TIMER) at least 4 ms after the last time.
 *
 * Scaling follows libqb's display code: a window shows the screen 1:1 at its
 * own size; with $RESIZE:STRETCH (or SMOOTH, which also filters) it opens at
 * the largest whole multiple of the screen that fits in three quarters of the
 * desktop, can be resized, and the screen is stretched to fill it; with
 * $RESIZE:ON the window can be resized and the screen keeps its size. The
 * runtime gives the window its size (qbrt_plat_window_size) and is told the
 * sizes that the user or the system gives it (docs/adr/1701-*.md).
 * _FULLSCREEN _STRETCH stretches to the whole
 * desktop, _FULLSCREEN _SQUAREPIXELS keeps the aspect ratio with black bars,
 * _SMOOTH filters. A full-screen request takes effect at the next presented
 * frame, as libqb applies it in its display callback.
 *
 * Closing the window ends the program as SYSTEM does, unless the program has
 * called _EXIT, which then reports it. Key presses, releases and focus
 * changes go to the runtime as platform events (qbrt_plat_poll_input). Game
 * controllers come from SDL's joystick API (pads.c). The mouse (#55) is
 * still the headless backend's: no input. Audio plays on an SDL audio device
 * (see the audio section below).
 *
 * When SDL cannot start video or open the window, the backend writes one line
 * to stderr and goes on without a window; with QBRT_WINDOW_REQUIRED=1 it
 * exits with status 1 instead, which CI uses so that a fallback cannot pass
 * unnoticed. SDL_VIDEODRIVER=dummy runs the window code with no display.
 *
 * This file and pads.c are the backend's host side: they make every SDL
 * call, inside the host operations of layer.h, which program.c runs through
 * qbrt_host_call. Host-driven, they run on the host's thread, as the window
 * systems of macOS and the mobile platforms require; straight through, on
 * the program's (docs/adr/1222-*.md).
 */
#define SDL_MAIN_HANDLED
#include <SDL.h>
#ifdef SDL_VIDEO_DRIVER_X11
#include <SDL_syswm.h> /* only the X11 key path needs it; on Windows it pulls in windows.h, whose mouse_event clashes with ours */
#endif

#include "../../platform.h"
#include "layer.h"
#include "pads.h"
#include "touch.h"
#include "../voices.h"
#ifdef __SWITCH__
#include "switch_host.h"
#endif

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int qbrt_sdl2_video;     /* 1 initialised, -1 failed, 0 not tried */
int qbrt_sdl2_closes;
int qbrt_sdl2_resized;
uint64_t qbrt_sdl2_last_show;
static SDL_Window *win;
static SDL_Renderer *ren;
static SDL_Texture *tex;
static int tex_w, tex_h;
static int resize_mode;  /* $RESIZE and _RESIZE: QBRT_RESIZE_OFF, _ON, _STRETCH or _SMOOTH */
static int resizable;    /* the open window can be resized */
static int fs_mode;     /* full-screen mode in effect: 0, 1 or 2 */
static int fs_request = -1, fs_smooth;
/* Caps Lock as X keeps it: read when the window opens, then toggled by each
 * press of the key (SDL's KMOD_CAPS did not follow it in key events). Num
 * Lock is kept the same way. */
static int caps_lock, num_lock; /* Num Lock likewise */
static unsigned char held[SDL_NUM_SCANCODES]; /* keys the program was told are down */
static void raw_keys_start(void);
static SDL_Rect shown;          /* where render() last put the screen */
static int pointer_gx, pointer_gy; /* the pointer on the desktop when last known */

static void video_fail(const char *what) {
    const char *req = qbrt_plat_getenv("QBRT_WINDOW_REQUIRED");
    if (req && !strcmp(req, "1")) {
        fprintf(stderr, "sdl2: %s: %s\n", what, SDL_GetError());
        exit(1);
    }
    fprintf(stderr, "sdl2: %s: %s; running without a window\n", what, SDL_GetError());
    fflush(stderr);
    qbrt_sdl2_video = -1;
}

int qbrt_sdl2_clipboard; /* 1 video started for the clipboard alone, -1 failed, 0 not tried */

static int video_start(void) {
    SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
#ifdef __vita__
    /* only the front screen makes mouse events (SDL's default; the back
     * panel is where a hand holds the console, docs/adr/1442-*.md) */
    SDL_SetHint(SDL_HINT_VITA_TOUCH_MOUSE_DEVICE, "0");
#endif
    SDL_SetMainReady();
    return SDL_InitSubSystem(SDL_INIT_VIDEO) == 0;
}

static int video_ready(void) {
    if (qbrt_sdl2_video == 0) {
        if (!video_start())
            video_fail("cannot start video");
        else
            qbrt_sdl2_video = 1;
    }
    return qbrt_sdl2_video == 1;
}

static char *set_title; /* _TITLE, kept for a window not yet open */
static SDL_Surface *set_icon; /* _ICON, kept for a window not yet open */
#if !QBRT_SDL2_MOBILE
/* The last _SCREENMOVE: 0 none, 1 _MIDDLE, 2 x and y; and _SCREENICON before
 * the window opens (docs/adr/1700-*.md) */
static int placed, place_x, place_y, first_minimised;

/* qb64pe's window has the corner of its frame at x and y, SDL's the corner of
 * the screen inside the frame. */
static void place_window(void) {
    int top = 0, left = 0;
    if (placed == 1) {
        SDL_SetWindowPosition(win, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED);
        return;
    }
    if (SDL_GetWindowBordersSize(win, &top, &left, NULL, NULL) != 0)
        top = left = 0;
    SDL_SetWindowPosition(win, place_x + left, place_y + top);
}
#endif

/* qb64pe opens its window as "Untitled" until _TITLE sets another
 * (libqb glut-main-thread.cpp; conformance/window-text/default.bas). */
static const char *window_title(void) {
    return set_title ? set_title : "Untitled";
}

#if !QBRT_SDL2_MOBILE && !defined(__SWITCH__) && !defined(__vita__) && !defined(__WIIU__)
#define WINDOW_HAS_SIZES 1 /* elsewhere the window is the display, which no program sizes */
#else
#define WINDOW_HAS_SIZES 0
#endif

/* The window's size, in the renderer's pixels (docs/adr/1701-*.md). The runtime
 * says what it should be (qbrt_plat_window_size) and is told every other size it
 * gets, whether from its user or from the system. The newest one waits here and not
 * in the event queue, which drops events when it is full. */
static int count_w = 640, count_h = 400; /* the size that the runtime counts with */
static int new_w, new_h, new_stays;      /* the size that waits, while qbrt_sdl2_resized, and its event's value */

/* Not every size that the window gets is its user's. A window manager may refuse the
 * size set, change it a little (to whole cells), give another one a moment later, or
 * apply it late, so that an older size is seen first. Taken for the user's, each would
 * make the runtime set a size again, for ever or in a window that gets smaller each
 * time. So:
 * - the size from before the last one set, or one set earlier, is looked at again
 *   LATE_MS after that; if the window still has it, it stays (the event's value 1);
 * - a size that comes instead of the one set stays at once when it is nearly that one,
 *   else the INSIST_TIMES-th time in a row; so does the size last told when it comes
 *   again less than INSIST_MS after the one set;
 * - another size as soon after that, or any less than QUIET_MS after it, may well be a
 *   user's, and stays the QUICK_TIMES-th time in a row.
 * A system that takes longer than QUIET_MS each time is not told from a user.
 * LATE_MS after a size stays only because of its time or number, the runtime may try once
 * more: a user who drags an edge is as quick. */
#define INSIST_MS 250u
#define INSIST_TIMES 3
#define QUICK_TIMES 9
#define QUIET_MS 1000u
#define NEARLY 16
#define LATE_MS 400u
#if WINDOW_HAS_SIZES
#define SETS 4
static struct {
    int w, h;
} sets[SETS];           /* the sizes set before the last one, and those around full screen */
static unsigned n_sets;
static int set_open;    /* a size was set and none told since */
static int set_reached; /* the window has had it */
static Uint32 set_at;   /* when that was */
static int from_w, from_h; /* the window's size just before that */
static enum { NO_CHECK, CHECK_LATE, CHECK_AGAIN } check; /* what is due at check_at */
static Uint32 check_at;
static int strikes, tried; /* strikes: up to QUICK_TIMES */
static int count_set;   /* count_w and count_h are a size set, not one told */

static void remember_size(int w, int h) {
    sets[n_sets % SETS].w = w;
    sets[n_sets++ % SETS].h = h;
}

static int old_size(int w, int h) {
    int i;
    if (!set_reached && w == from_w && h == from_h)
        return 1;
    for (i = 0; i < SETS; i++)
        if (w == sets[i].w && h == sets[i].h)
            return 1;
    return 0;
}

static void tell_size(int w, int h, int stays) {
    new_w = w;
    new_h = h;
    new_stays = stays;
    qbrt_sdl2_resized = 1;
}

static int window_pixels(int *w, int *h) {
    return win && ren && SDL_GetRendererOutputSize(ren, w, h) == 0 && *w > 0 && *h > 0;
}
#endif

/* The program has changed its screen or the _RESIZE state. */
static void new_sizes(void) {
#if WINDOW_HAS_SIZES
    strikes = tried = 0;
#endif
}

static void size_changed(void) {
#if WINDOW_HAS_SIZES
    int w, h, nearly = 0;
    Uint32 since = SDL_GetTicks() - set_at;
    if (!window_pixels(&w, &h) || (qbrt_sdl2_resized && w == new_w && h == new_h))
        return;
    qbrt_sdl2_resized = 0;
    if (w == count_w && h == count_h) {
        set_reached = 1;
        if (check == CHECK_LATE)
            check = NO_CHECK;
        return;
    }
    if (fs_mode) {
        tell_size(w, h, 0);
        return;
    }
    if (set_open && since < LATE_MS && old_size(w, h)) {
        check = CHECK_LATE;
        check_at = set_at + LATE_MS;
        return;
    }
    check = NO_CHECK;
    if (!set_open || (set_reached && since >= QUIET_MS))
        strikes = tried = 0;
    else if (!set_reached && abs(w - count_w) <= NEARLY && abs(h - count_h) <= NEARLY)
        nearly = 1;
    else
        strikes += set_reached && (since >= INSIST_MS || w != new_w || h != new_h) ? 1 : QUICK_TIMES / INSIST_TIMES;
    tell_size(w, h, nearly || strikes >= QUICK_TIMES);
    if (new_stays && !nearly && !tried) {
        check = CHECK_AGAIN;
        check_at = SDL_GetTicks() + LATE_MS;
    }
#endif
}

static void check_size(void) {
#if WINDOW_HAS_SIZES
    int w, h, again = check == CHECK_AGAIN;
    if (check == NO_CHECK || fs_mode || qbrt_sdl2_resized || (Sint32)(SDL_GetTicks() - check_at) < 0)
        return;
    check = NO_CHECK;
    if (!window_pixels(&w, &h) || (w == count_w && h == count_h) != again)
        return;
    tell_size(w, h, !again);
    if (again) {
        tried = 1;
    } else if (set_reached && !tried) {
        check = CHECK_AGAIN;
        check_at = SDL_GetTicks() + LATE_MS;
    }
#endif
}

static void set_window_size(void) {
#if !QBRT_SDL2_MOBILE
    int ww, wh, ow, oh, w = count_w, h = count_h;
    SDL_GetWindowSize(win, &ww, &wh);
    if (SDL_GetRendererOutputSize(ren, &ow, &oh) != 0 || ow < 1 || oh < 1) {
        ow = ww;
        oh = wh;
    }
    if (ow != ww || oh != wh) {
        w = (int)((int64_t)w * ww / ow);
        h = (int)((int64_t)h * wh / oh);
    }
#if WINDOW_HAS_SIZES
    from_w = ow;
    from_h = oh;
    set_open = 1;
    set_reached = 0;
    check = NO_CHECK;
#endif
    SDL_SetWindowSize(win, w, h);
#if WINDOW_HAS_SIZES
    set_at = SDL_GetTicks();
#endif
    size_changed();
#endif
}

void qbrt_sdl2_op_size(void *arg) {
    const qbrt_sdl2_size *sz = arg;
#if WINDOW_HAS_SIZES
    if (count_set && (sz->w != count_w || sz->h != count_h))
        remember_size(count_w, count_h);
    count_set = 1;
#endif
    count_w = sz->w;
    count_h = sz->h;
    qbrt_sdl2_resized = 0;
    if (win && fs_mode == 0)
        set_window_size();
}

/* The largest whole multiple of the screen that fits in three quarters of the desktop. */
void qbrt_sdl2_op_enlarge(void *arg) {
    qbrt_sdl2_size *sz = arg;
#if !QBRT_SDL2_MOBILE
    SDL_Rect r;
#endif
    sz->times = 0;
#if !QBRT_SDL2_MOBILE
    if (video_ready() && SDL_GetDisplayUsableBounds(0, &r) == 0) {
        int kx = r.w * 3 / 4 / sz->w, ky = r.h * 3 / 4 / sz->h;
        sz->times = kx < ky ? kx : ky;
        if (sz->times < 1)
            sz->times = 1;
    }
#endif
}

static void destroy_window(void) {
    if (tex)
        SDL_DestroyTexture(tex);
    if (ren)
        SDL_DestroyRenderer(ren);
    if (win)
        SDL_DestroyWindow(win);
    tex = NULL;
    ren = NULL;
    win = NULL;
}

/* A window and a texture for a w x h screen; 0 when there is none. */
static int window_for(int w, int h) {
    if (!video_ready())
        return 0;
    if (!win) {
#if QBRT_SDL2_MOBILE
        /* the whole screen, the system bars hidden (docs/adr/1072-*.md) */
        win = SDL_CreateWindow(window_title(), SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, count_w, count_h,
                               SDL_WINDOW_FULLSCREEN_DESKTOP);
#else
        win = SDL_CreateWindow(window_title(), placed == 2 ? place_x : (int)SDL_WINDOWPOS_CENTERED,
                               placed == 2 ? place_y : (int)SDL_WINDOWPOS_CENTERED, count_w, count_h,
                               resize_mode ? SDL_WINDOW_RESIZABLE : 0);
#endif
        if (!win) {
            video_fail("cannot open a window");
            return 0;
        }
        ren = SDL_CreateRenderer(win, -1, 0);
        if (!ren) {
            video_fail("cannot render to the window");
            destroy_window();
            return 0;
        }
        resizable = resize_mode != QBRT_RESIZE_OFF;
        if (set_icon)
            SDL_SetWindowIcon(win, set_icon);
#if !QBRT_SDL2_MOBILE
        if (placed == 2)
            place_window();
        if (first_minimised)
            SDL_MinimizeWindow(win);
#endif
        raw_keys_start();
        caps_lock = (SDL_GetModState() & KMOD_CAPS) != 0;
        num_lock = (SDL_GetModState() & KMOD_NUM) != 0;
        SDL_GetGlobalMouseState(&pointer_gx, &pointer_gy);
    }
    if (!tex || w != tex_w || h != tex_h) {
        new_sizes();
        if (tex)
            SDL_DestroyTexture(tex);
        tex = SDL_CreateTexture(ren, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, w, h);
        if (!tex) {
            video_fail("cannot make a texture");
            destroy_window();
            return 0;
        }
        SDL_SetTextureBlendMode(tex, SDL_BLENDMODE_NONE);
        tex_w = w;
        tex_h = h;
    }
    return 1;
}

/* SDL gives the window in full screen no other borders, so that waits for its end. */
static void set_resizable(void) {
#if WINDOW_HAS_SIZES
    int want = resize_mode != QBRT_RESIZE_OFF;
    if (!win || fs_mode != 0 || want == resizable)
        return;
    resizable = want;
    SDL_SetWindowResizable(win, want ? SDL_TRUE : SDL_FALSE);
#endif
}

static void apply_fullscreen(void) {
    int req = fs_request;
    if (req < 0)
        return;
    fs_request = -1;
#if QBRT_SDL2_MOBILE
    /* the window stays full screen (docs/adr/1072-*.md); render() keeps the aspect */
    fs_mode = req;
    return;
#endif
    if (SDL_SetWindowFullscreen(win, req ? SDL_WINDOW_FULLSCREEN_DESKTOP : 0) != 0)
        return;
#if WINDOW_HAS_SIZES
    if (!req != !fs_mode)
        remember_size(count_w, count_h);
#endif
    fs_mode = req;
    set_resizable(); /* the runtime gives the window its size (gfx/qbrt_window.c) */
}

/* Draws the texture into the window: libqb's screen placement (x1, y1, x2,
 * y2 in its display code) for the mode in effect. */
static void render(void) {
    int ow, oh;
    SDL_Rect d;
    if (!win || !tex)
        return;
    if (SDL_GetRendererOutputSize(ren, &ow, &oh) != 0)
        return;
    d.x = 0;
    d.y = 0;
    d.w = tex_w;
    d.h = tex_h;
    if (ow != tex_w || oh != tex_h) {
        if (fs_mode == 2) {
            float wr = (float)ow / (float)oh, sr = (float)tex_w / (float)tex_h;
            d.w = ow;
            d.h = oh;
            if (wr > sr) {
                int z = (int)((float)oh * sr);
                d.x = ow / 2 - z / 2;
                d.w = z;
            } else if (wr < sr) {
                int z = (int)((float)ow / sr);
                d.y = oh / 2 - z / 2;
                d.h = z;
            }
        } else if (fs_mode == 1 || resize_mode >= QBRT_RESIZE_STRETCH) {
            d.w = ow;
            d.h = oh;
        }
    }
#if QBRT_SDL2_MOBILE
    /* The window is the whole screen: the screen keeps its aspect ratio there
     * (docs/adr/1072-*.md), beside the touch controls when they are on. */
    if (1) {
#else
    if (qbrt_sdl2_touch_on()) {
#endif
        SDL_Rect g = {0, 0, ow, oh};
        float sr = (float)tex_w / (float)tex_h;
        if (qbrt_sdl2_touch_on())
            g = qbrt_sdl2_touch_game(ow, oh);
        d = g;
        if ((float)g.w / (float)g.h > sr) {
            d.w = (int)((float)g.h * sr);
            d.x = g.x + g.w / 2 - d.w / 2;
        } else {
            d.h = (int)((float)g.w / sr);
            d.y = g.y + g.h / 2 - d.h / 2;
        }
    }
#if SDL_VERSION_ATLEAST(2, 0, 12)
    SDL_SetTextureScaleMode(tex, resize_mode == QBRT_RESIZE_SMOOTH || (fs_mode && fs_smooth) ? SDL_ScaleModeLinear : SDL_ScaleModeNearest);
#endif
    shown = d;
    SDL_SetRenderDrawColor(ren, 0, 0, 0, 255);
    SDL_RenderClear(ren);
    SDL_RenderCopy(ren, tex, NULL, &d);
    qbrt_sdl2_touch_draw(ren, ow, oh);
    SDL_RenderPresent(ren);
}

/* Input events read from the window and not yet fetched by the runtime. */
#define EVQ_SIZE 1024u
static qbrt_input_event evq[EVQ_SIZE];
static unsigned evq_head, evq_n;

static qbrt_input_event *queue_event(int type, int code, int value, int mods) {
    static qbrt_input_event dropped;
    unsigned i;
    if (evq_n == EVQ_SIZE)
        return &dropped;
    i = (evq_head + evq_n++) % EVQ_SIZE;
    memset(&evq[i], 0, sizeof evq[i]);
    evq[i].type = type;
    evq[i].code = code;
    evq[i].value = value;
    evq[i].mods = mods;
    return &evq[i];
}

/* A pointer position in the window's pixels, as render() draws in them
 * (SDL gives it in the window's points). */
static void mouse_event(int type, int code, int value, int x, int y) {
    qbrt_input_event *ev = queue_event(type, code, value, 0);
    int ww, wh, ow, oh;
    SDL_GetWindowSize(win, &ww, &wh);
    if (SDL_GetRendererOutputSize(ren, &ow, &oh) == 0 && ww > 0 && wh > 0 && (ow != ww || oh != wh)) {
        x = (int)((int64_t)x * ow / ww);
        y = (int)((int64_t)y * oh / wh);
    }
    ev->x = x;
    ev->y = y;
}

/* SDL's mouse events as the X11 buttons freeglut reports to qb64pe: 1 to 3
 * left, middle, right, 8 and 9 the side buttons; each wheel step a press and
 * a release of 4 (up), 5 (down), 6 (left) or 7 (right), as X11 sends them. */
static void wheel_steps(int up, int down, int n, int x, int y) {
    int b = n > 0 ? up : down;
    if (n < 0)
        n = -n;
    while (n-- > 0) {
        mouse_event(QBRT_EV_MOUSE_BUTTON, b, 1, x, y);
        mouse_event(QBRT_EV_MOUSE_BUTTON, b, 0, x, y);
    }
}

/* When the pointer enters the window SDL reports the crossing and then a
 * motion to where the pointer is, and drops the X11 motion that comes with
 * it when that is to the same place. freeglut, and so qb64pe, reports only
 * the motion (freeglut_main.c, fgHandleEvent: EnterNotify calls the entry
 * callback). So SDL's motion stands for X11's, except when the pointer did
 * not move, as when the window opens or reappears under it: a crossing's
 * motion to where the pointer was last known on the desktop (when the window
 * opened, or at the last motion) is dropped (win_mouse,
 * win_exit_mouse_shown). */
static int enter_motion;

/* A finger on the screen beside the touch controls (touch.c): x, y in the
 * renderer's pixels, given to mouse_event in the window's. */
static void touch_mouse(int type, int down, int x, int y) {
    int ww, wh, ow, oh;
    SDL_GetWindowSize(win, &ww, &wh);
    if (SDL_GetRendererOutputSize(ren, &ow, &oh) == 0 && ow > 0 && oh > 0) {
        x = (int)((int64_t)x * ww / ow);
        y = (int)((int64_t)y * wh / oh);
    }
    mouse_event(type, type == QBRT_EV_MOUSE_BUTTON ? 1 : 0, down, x, y);
}

static void mouse_sdl_event(const SDL_Event *e) {
    static const int buttons[6] = {0, 1, 2, 3, 8, 9};
    int x, y, wx, wy, same;
    if (e->type == SDL_MOUSEMOTION) {
        SDL_GetWindowPosition(win, &wx, &wy);
        same = wx + e->motion.x == pointer_gx && wy + e->motion.y == pointer_gy;
        pointer_gx = wx + e->motion.x;
        pointer_gy = wy + e->motion.y;
        if (enter_motion) {
            enter_motion = 0;
            if (same)
                return;
        }
        mouse_event(QBRT_EV_MOUSE_MOVE, 0, 0, e->motion.x, e->motion.y);
    } else if (e->type == SDL_MOUSEBUTTONDOWN || e->type == SDL_MOUSEBUTTONUP) {
        if (e->button.button >= 1 && e->button.button <= 5)
            mouse_event(QBRT_EV_MOUSE_BUTTON, buttons[e->button.button], e->type == SDL_MOUSEBUTTONDOWN, e->button.x,
                        e->button.y);
    } else if (e->type == SDL_MOUSEWHEEL) {
        int dy = e->wheel.y, dx = e->wheel.x;
        if (e->wheel.direction == SDL_MOUSEWHEEL_FLIPPED) {
            dy = -dy;
            dx = -dx;
        }
        SDL_GetMouseState(&x, &y);
        wheel_steps(4, 5, dy, x, y);
        wheel_steps(7, 6, dx, x, y);
    }
}

/* libqb's environment_2d__screen_x1, _y1 and _x_scale, _y_scale: where
 * render() last put the screen, in the window's pixels (program.c,
 * qbrt_plat_screen_place). */
void qbrt_sdl2_op_place(void *arg) {
    qbrt_sdl2_place *p = arg;
    p->shown = win && tex && shown.w > 0 && shown.h > 0;
    if (!p->shown)
        return;
    p->x1 = shown.x;
    p->y1 = shown.y;
    p->x_scale = (float)shown.w / (float)tex_w;
    p->y_scale = (float)shown.h / (float)tex_h;
}

/* An SDL key event as the platform's: SDL_Scancode values are the USB HID
 * usage IDs (SDL_scancode.h), so the scancode is passed on and the runtime's
 * table (qbrt_keys.c) gives the qb64pe codes. A repeat is a release and a
 * press, which is what qb64pe's freeglut gets from X11's auto-repeat: it
 * leaves key repeat on and does not ask for detectable auto-repeat
 * (freeglut_init.c, fgState.KeyRepeat = GLUT_KEY_REPEAT_ON). The modifier
 * keys do not repeat under X11 (xkb/compat/basic: interpret.repeat = False
 * for the interpretations that make them modifiers), so a repeat of one (which SDL
 * can also report for a modifier it pressed itself on a focus change) is
 * dropped. */
static void key_event(const SDL_KeyboardEvent *k) {
    int mods = 0;
    if (k->keysym.mod & KMOD_SHIFT)
        mods |= QBRT_MOD_SHIFT;
    if (k->keysym.mod & KMOD_CTRL)
        mods |= QBRT_MOD_CTRL;
    if (k->keysym.mod & KMOD_ALT)
        mods |= QBRT_MOD_ALT;
    held[k->keysym.scancode] = k->type == SDL_KEYDOWN;
    if (caps_lock)
        mods |= QBRT_MOD_CAPS;
    if (num_lock)
        mods |= QBRT_MOD_NUM;
    if (k->type == SDL_KEYDOWN && !k->repeat && k->keysym.scancode == SDL_SCANCODE_CAPSLOCK)
        caps_lock = !caps_lock;
    if (k->type == SDL_KEYDOWN && !k->repeat && k->keysym.scancode == SDL_SCANCODE_NUMLOCKCLEAR)
        num_lock = !num_lock;
    if (k->type == SDL_KEYDOWN && k->repeat) {
        if (k->keysym.scancode >= SDL_SCANCODE_LCTRL && k->keysym.scancode <= SDL_SCANCODE_RGUI)
            return;
        queue_event(QBRT_EV_KEY, (int)k->keysym.scancode, 0, mods);
    }
    queue_event(QBRT_EV_KEY, (int)k->keysym.scancode, k->type == SDL_KEYDOWN, mods);
}

/* Under X11 qb64pe gets only the server's key events (freeglut), and
 * releases the modifier keys itself on a focus loss (qb64_os_event_linux,
 * here the runtime's QBRT_EV_FOCUS). SDL also makes key events of its own:
 * when the window loses the focus it releases every key it has down
 * (SDL_SetKeyboardFocus, SDL_ResetKeyboard), and when the window gets the
 * focus or a KeymapNotify arrives it presses the modifier keys the server
 * has down and releases the keys it does not (X11_ReconcileKeyboardState).
 * It then drops the server's release of a key it has released itself, so a
 * key held while the focus leaves and comes back would never be reported
 * released (win_keydown).
 *
 * So under X11 the backend has SDL pass on the server's events too
 * (SDL_SYSWMEVENT, which SDL queues just before the events it makes from
 * each one): an SDL key event counts only when it is the first one of its
 * direction after the server's key event, and a server release that SDL
 * will drop (the key is up as far as SDL knows) is passed on directly when
 * the program was told the key is down. The scancode for a server keycode
 * is the one SDL gave its last press.
 *
 * Text input is stopped under every video driver, as freeglut uses no input
 * method and the keys are read as key events only. Under X11 an input method
 * can filter key events, and SDL then makes key events with no server event
 * before them. Under Wayland, while text input is on, the compositor sends
 * keys through its input method: KDE's plasma-keyboard holds back each key
 * that has accented forms until it is released and then sends the press and
 * the release together, so _KEYDOWN never saw the key down (#271). */
static int raw_keys;      /* the server's key events arrive (SDL_SYSWMEVENT) */
static int raw_dir;       /* 1 KeyPress, -1 KeyRelease not yet matched, 0 none */
static unsigned raw_kc;   /* its keycode */
static unsigned char kc_scan[256];               /* SDL's scancode for each keycode */
static unsigned char sdl_down[SDL_NUM_SCANCODES]; /* SDL's own key state */

static void raw_keys_start(void) {
#ifdef SDL_VIDEO_DRIVER_X11
    const char *d = SDL_GetCurrentVideoDriver();
#endif
    SDL_StopTextInput();
#ifdef SDL_VIDEO_DRIVER_X11
    if (d && !strcmp(d, "x11")) {
        SDL_EventState(SDL_SYSWMEVENT, SDL_ENABLE);
        raw_keys = 1;
    }
#endif
}

#ifdef SDL_VIDEO_DRIVER_X11
static void raw_event(const SDL_SysWMmsg *m) {
    const XEvent *x = &m->msg.x11.event;
    unsigned sc;
    int mods = 0;
    raw_dir = 0;
    if (m->subsystem != SDL_SYSWM_X11 || (x->type != KeyPress && x->type != KeyRelease) || x->xkey.keycode > 255)
        return;
    raw_kc = x->xkey.keycode;
    if (x->type == KeyPress) {
        raw_dir = 1;
        return;
    }
    sc = kc_scan[raw_kc];
    if (sc && !sdl_down[sc]) {
        if (!held[sc])
            return;
        if (x->xkey.state & ShiftMask)
            mods |= QBRT_MOD_SHIFT;
        if (x->xkey.state & ControlMask)
            mods |= QBRT_MOD_CTRL;
        if (x->xkey.state & Mod1Mask)
            mods |= QBRT_MOD_ALT;
        if (caps_lock)
            mods |= QBRT_MOD_CAPS;
        if (num_lock)
            mods |= QBRT_MOD_NUM;
        held[sc] = 0;
        queue_event(QBRT_EV_KEY, (int)sc, 0, mods);
        return;
    }
    raw_dir = -1;
}
#endif

static void sdl_key(const SDL_KeyboardEvent *k) {
    int dir = k->type == SDL_KEYDOWN ? 1 : -1;
    SDL_Scancode sc = k->keysym.scancode;
    if ((unsigned)sc >= SDL_NUM_SCANCODES)
        return;
    sdl_down[sc] = dir > 0;
    if (raw_keys) {
        if (raw_dir != dir)
            return;
        raw_dir = 0;
        if (dir > 0)
            kc_scan[raw_kc] = (unsigned char)sc;
    }
    key_event(k);
}

/* Reads the window's events; joystick events go to pads.c. */
static void pump(void) {
    SDL_Event e;
    if (qbrt_sdl2_video != 1 && qbrt_sdl2_clipboard != 1)
        return;
    while (SDL_PollEvent(&e)) {
        if (e.type == SDL_QUIT) {
            qbrt_sdl2_closes++;
        } else if (e.type == SDL_KEYDOWN || e.type == SDL_KEYUP) {
            sdl_key(&e.key);
#ifdef SDL_VIDEO_DRIVER_X11
        } else if (e.type == SDL_SYSWMEVENT) {
            raw_event(e.syswm.msg);
#endif
        } else if (e.type == SDL_MOUSEMOTION || e.type == SDL_MOUSEBUTTONDOWN || e.type == SDL_MOUSEBUTTONUP ||
                   e.type == SDL_MOUSEWHEEL) {
            mouse_sdl_event(&e);
        } else if (e.type == SDL_FINGERDOWN || e.type == SDL_FINGERMOTION || e.type == SDL_FINGERUP) {
            int ow, oh;
            if (ren && SDL_GetRendererOutputSize(ren, &ow, &oh) == 0 && qbrt_sdl2_touch_event(&e, ow, oh, touch_mouse))
                render();
        } else if (e.type == SDL_WINDOWEVENT) {
            if (e.window.event == SDL_WINDOWEVENT_SIZE_CHANGED)
                size_changed();
            if (e.window.event == SDL_WINDOWEVENT_EXPOSED || e.window.event == SDL_WINDOWEVENT_SIZE_CHANGED)
                render();
            else if (e.window.event == SDL_WINDOWEVENT_ENTER)
                enter_motion = 1;
            else if (e.window.event == SDL_WINDOWEVENT_FOCUS_LOST)
                queue_event(QBRT_EV_FOCUS, 0, 0, 0);
            else if (e.window.event == SDL_WINDOWEVENT_FOCUS_GAINED)
                queue_event(QBRT_EV_FOCUS, 0, 1, 0);
        } else {
            qbrt_sdl2_pad_event(&e);
        }
    }
    check_size();
#ifdef __SWITCH__
    {
        /* SDL's Switch port sends no focus events; libnx's applet hook,
         * run while SDL pumps, tells (switch_main.c) */
        int in_focus;
        if (qbrt_switch_focus_changed(&in_focus))
            queue_event(QBRT_EV_FOCUS, 0, in_focus, 0);
    }
#endif
}

/* Reads the window's events and fetches the next one (program.c,
 * qbrt_plat_poll_input). A size that waits comes before them and is fetched by itself. */
void qbrt_sdl2_op_input(void *arg) {
    qbrt_sdl2_input *in = arg;
    if (!in->size_only)
        pump();
    in->got = in->size_only && qbrt_sdl2_resized;
    if (in->got) {
        qbrt_sdl2_resized = 0;
        memset(in->ev, 0, sizeof *in->ev);
        in->ev->type = QBRT_EV_RESIZE;
        in->ev->value = new_stays;
        in->ev->x = count_w = new_w;
        in->ev->y = count_h = new_h;
#if WINDOW_HAS_SIZES
        set_open = count_set = 0;
#endif
        return;
    }
    in->got = !in->size_only && !qbrt_sdl2_resized && evq_n != 0;
    if (!in->got)
        return;
    *in->ev = evq[evq_head];
    evq_head = (evq_head + 1) % EVQ_SIZE;
    evq_n--;
}

void qbrt_sdl2_op_pump(void *unused) {
    (void)unused;
    pump();
}

void qbrt_sdl2_pump_input(void) {
    SDL_Event e;
    if (qbrt_sdl2_video == 1) {
        pump();
        return;
    }
    while (SDL_PollEvent(&e))
        qbrt_sdl2_pad_event(&e);
}

static void show(const uint32_t *bgra, int w, int h) {
    if (w <= 0 || h <= 0 || !window_for(w, h))
        return;
    SDL_UpdateTexture(tex, NULL, bgra, w * 4);
    apply_fullscreen();
    render();
    qbrt_sdl2_last_show = qbrt_headless_time_ns();
}

/* A frame for the window: a _DISPLAY frame, then the window's events, or a
 * frame of automatic display (program.c). */
void qbrt_sdl2_op_show(void *arg) {
    qbrt_sdl2_frame *f = arg;
    show(f->px, f->w, f->h);
    if (f->pump)
        pump();
}

void qbrt_sdl2_op_title(void *title) {
    size_t n = strlen(title) + 1;
    char *copy = malloc(n);
    if (!copy)
        return;
    memcpy(copy, title, n);
    free(set_title);
    set_title = copy;
    if (win)
        SDL_SetWindowTitle(win, set_title);
}

void qbrt_sdl2_op_icon(void *arg) {
    const qbrt_sdl2_frame *f = arg;
    SDL_Surface *s = SDL_CreateRGBSurfaceWithFormat(0, f->w, f->h, 32, SDL_PIXELFORMAT_ARGB8888);
    int y;
    if (!s)
        return;
    for (y = 0; y < f->h; y++)
        memcpy((uint8_t *)s->pixels + (size_t)y * (size_t)s->pitch, f->px + (size_t)y * (size_t)f->w, (size_t)f->w * 4);
    if (set_icon)
        SDL_FreeSurface(set_icon);
    set_icon = s;
    if (win)
        SDL_SetWindowIcon(win, set_icon);
}

void qbrt_sdl2_op_move(void *arg) {
#if !QBRT_SDL2_MOBILE
    const qbrt_sdl2_move *m = arg;
    placed = m->middle ? 1 : 2;
    place_x = m->x;
    place_y = m->y;
    if (win)
        place_window();
#else
    (void)arg;
#endif
}

void qbrt_sdl2_op_minimise(void *unused) {
    (void)unused;
#if !QBRT_SDL2_MOBILE
    if (win)
        SDL_MinimizeWindow(win);
    else
        first_minimised = 1;
#endif
}

/* The system clipboard needs SDL's video system, not a window. A program that
 * has not opened one starts it here, in silence: with no display the program's
 * own store answers, as in qb64pe. */
static int clipboard_ready(void) {
    const char *driver;
    if (!qbrt_sdl2_video && qbrt_sdl2_clipboard == 0) {
        int usable = 1;
#if defined(__vita__) || defined(__SWITCH__) || defined(__WIIU__)
        usable = 0; /* no clipboard, and video would take the text console */
#elif defined(__linux__) && !defined(__ANDROID__)
        /* without a display server SDL may take over the text console (kmsdrm) */
        usable = SDL_getenv("DISPLAY") || SDL_getenv("WAYLAND_DISPLAY") || SDL_getenv("SDL_VIDEODRIVER");
#endif
        qbrt_sdl2_clipboard = usable && video_start() ? 1 : -1;
    }
    if ((qbrt_sdl2_video ? qbrt_sdl2_video : qbrt_sdl2_clipboard) != 1)
        return 0;
    driver = SDL_GetCurrentVideoDriver();
    return driver && strcmp(driver, "dummy") != 0; /* no display: only the store */
}

static int valid_utf8(const char *text) {
    const unsigned char *p = (const unsigned char *)text;
    while (*p) {
        unsigned c = *p++, min;
        int more;
        if (c < 0x80)
            continue;
        if (c >= 0xC2 && c <= 0xDF)
            more = 1, min = 0x80, c &= 0x1F;
        else if (c >= 0xE0 && c <= 0xEF)
            more = 2, min = 0x800, c &= 0x0F;
        else if (c >= 0xF0 && c <= 0xF4)
            more = 3, min = 0x10000, c &= 0x07;
        else
            return 0;
        for (; more; more--, p++) {
            if ((*p & 0xC0) != 0x80)
                return 0;
            c = c << 6 | (*p & 0x3F);
        }
        if (c < min || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF))
            return 0;
    }
    return 1;
}

/* X11 and Wayland carry bytes, as qb64pe sends them; the other systems take
 * Unicode text only, and get an empty text for bytes that are not UTF-8. */
void qbrt_sdl2_op_clipboard_set(void *text) {
    const char *driver;
    if (!clipboard_ready())
        return;
    driver = SDL_GetCurrentVideoDriver();
    if (driver && (!strcmp(driver, "x11") || !strcmp(driver, "wayland")))
        SDL_SetClipboardText(text);
    else
        SDL_SetClipboardText(valid_utf8(text) ? text : "");
}

void qbrt_sdl2_op_clipboard_get(void *arg) {
    char **out = arg, *text;
    *out = NULL;
    if (!clipboard_ready())
        return;
    text = SDL_GetClipboardText();
    if (text) {
        size_t n = strlen(text) + 1;
        *out = malloc(n);
        if (*out)
            memcpy(*out, text, n);
    }
    SDL_free(text);
}

/* A desktop to show a dialog on. A program that has no window yet, or never
 * has one, can still show a dialog where there is a display. */
void qbrt_sdl2_op_dialogs(void *usable) {
    const char *driver = qbrt_sdl2_video == 1 ? SDL_GetCurrentVideoDriver() : SDL_getenv("SDL_VIDEODRIVER");
    int ok = qbrt_sdl2_video >= 0 && !(driver && (!strcmp(driver, "dummy") || !strcmp(driver, "offscreen")));
#if defined(__vita__) || defined(__SWITCH__) || defined(__WIIU__)
    ok = 0;
#elif defined(__linux__) && !defined(__ANDROID__)
    ok = ok && (SDL_getenv("DISPLAY") || SDL_getenv("WAYLAND_DISPLAY"));
#endif
    *(int *)usable = ok;
}

/* The buttons are numbered as qb64pe's answers. Closing the box is a cancel. */
void qbrt_sdl2_op_message(void *message) {
    static const struct {
        int n;
        struct {
            int id;
            const char *text;
        } button[3];
    } sets[] = {{1, {{1, "OK"}}}, {2, {{1, "OK"}, {0, "Cancel"}}}, {2, {{1, "Yes"}, {0, "No"}}}, {3, {{1, "Yes"}, {2, "No"}, {0, "Cancel"}}}};
    qbrt_sdl2_message *m = message;
    const qbrt_dialog *d = m->d;
    SDL_MessageBoxButtonData buttons[3];
    SDL_MessageBoxData box;
    int i, n = sets[d->buttons].n, chosen = -1, first = 0;
    for (i = 0; i < n; i++)
        if (sets[d->buttons].button[i].id == d->button)
            first = i;
    for (i = 0; i < n; i++) {
        buttons[i].flags = (i == first ? SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT : 0) | (i == n - 1 ? SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT : 0);
        buttons[i].buttonid = sets[d->buttons].button[i].id;
        buttons[i].text = sets[d->buttons].button[i].text;
    }
    memset(&box, 0, sizeof box);
    box.flags = d->icon == QBRT_ICON_ERROR ? SDL_MESSAGEBOX_ERROR : d->icon == QBRT_ICON_WARNING ? SDL_MESSAGEBOX_WARNING : SDL_MESSAGEBOX_INFORMATION;
#if SDL_VERSION_ATLEAST(2, 0, 12)
    box.flags |= SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT;
#endif
    box.window = win;
    box.title = d->title;
    box.message = d->text;
    box.numbuttons = n;
    box.buttons = buttons;
    qbrt_sdl2_keep_status(1); /* SDL shows it in a child process under X11 */
    m->button = SDL_ShowMessageBox(&box, &chosen) == 0 && chosen > 0 ? chosen : 0;
    qbrt_sdl2_keep_status(0);
}

void qbrt_sdl2_op_resize(void *mode) {
    resize_mode = *(int *)mode;
    set_resizable();
    new_sizes();
}

void qbrt_sdl2_op_fullscreen(void *arg) {
    qbrt_sdl2_fullscreen *fs = arg;
    fs_request = fs->mode;
    fs_smooth = fs->smooth;
}

void qbrt_sdl2_op_fullscreen_mode(void *arg) {
    qbrt_sdl2_fullscreen *fs = arg;
    fs->mode = fs_mode;
}

/* Only once the window's video is up: a program without a window reads 0
 * (qb64pe's func__desktopwidth needs a display). */
void qbrt_sdl2_op_desktop(void *arg) {
    qbrt_sdl2_size *sz = arg;
    SDL_DisplayMode m;
    sz->w = 0;
    sz->h = 0;
    if (qbrt_sdl2_video == 1 && SDL_GetDesktopDisplayMode(0, &m) == 0) {
        sz->w = m.w;
        sz->h = m.h;
    }
}

/* Audio (docs/adr/1057-*.md, docs/adr/1622-*.md). The raw queue and the voices
 * of SOUND and PLAY play on SDL's default device: its callback, on SDL's audio
 * thread, adds the queues up (voices.h), and it neither allocates, frees, prints
 * nor waits but for the device's lock, which SDL holds around it.
 * _SNDRAWLEN counts the raw frames not yet handed to it, as qb64pe's does
 * (RawStream's producer and consumer frames not yet read by miniaudio); the
 * device's own period buffer is in neither. An empty queue plays silence.
 * Every pushed frame goes through the headless backend first, so
 * QBRT_AUDIO_WAV captures exactly what is queued raw, and the voices where
 * the clock says they are heard.
 *
 * The device opens at the first audio call, at the default device's own
 * rate when SDL reports one (qb64pe's miniaudio engine opens at the native
 * rate), else 48000 Hz; _SNDRATE is the rate it got. With
 * QBRT_AUDIO_DRAIN=never no device is opened and the headless queue
 * accumulates. When SDL cannot open a device the backend writes one line to
 * stderr and the headless queue drains in real time at 48000 Hz, as qb64pe
 * falls back to miniaudio's null device; QBRT_AUDIO_REQUIRED=1 makes that an
 * exit with status 1. QBRT_AUDIO_LOG=1 writes the shortest and longest queue
 * read in each second to stderr. */
static int audio;          /* 1 device open, -1 headless queue, 0 not tried */
static SDL_AudioDeviceID audio_dev;
static int audio_freq, audio_log;
static uint64_t log_t0, log_reads;
static size_t log_min, log_max;
static voices_queues queues; /* read and linked under the device's lock */

/* SDL calls this on its audio thread. */
void SDLCALL qbrt_sdl2_play_queues(void *unused, Uint8 *out, int bytes) {
    (void)unused;
    voices_read(&queues, (float *)(void *)out, (size_t)bytes / (2 * sizeof(float)));
}

/* Links what was made for each queue, in one go, and frees what has been played. */
static void queue_blocks(voices_block *const made[VOICES_QUEUES]) {
    voices_block *used;
    SDL_LockAudioDevice(audio_dev);
    for (int q = 0; q < VOICES_QUEUES; q++)
        voices_link(&queues, q, made[q]);
    used = voices_take_used(&queues);
    SDL_UnlockAudioDevice(audio_dev);
    voices_free(used);
}

static void audio_fail(const char *what) {
    const char *req = qbrt_plat_getenv("QBRT_AUDIO_REQUIRED");
    if (req && !strcmp(req, "1")) {
        fprintf(stderr, "sdl2: %s: %s\n", what, SDL_GetError());
        exit(1);
    }
    fprintf(stderr, "sdl2: %s: %s; audio plays to no device\n", what, SDL_GetError());
    fflush(stderr);
    qbrt_headless_audio_drain_realtime();
    audio = -1;
}

/* About 10 ms, as miniaudio's default period: the smallest power of two
 * frames that is at least freq / 100. */
static Uint16 period_frames(int freq) {
    Uint16 n = 64;
    while (n < freq / 100 && n < 8192)
        n *= 2;
    return n;
}

static int audio_ready(void) {
    SDL_AudioSpec want, have;
    const char *log;
    if (audio)
        return audio == 1;
    if (qbrt_headless_audio_drain() == 0) {
        audio = -1;
        return 0;
    }
    SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
    SDL_SetMainReady();
    if (SDL_InitSubSystem(SDL_INIT_AUDIO) != 0) {
        audio_fail("cannot start audio");
        return 0;
    }
    SDL_zero(want);
    want.freq = 48000;
#if SDL_VERSION_ATLEAST(2, 24, 0)
    {
        SDL_AudioSpec def;
        if (SDL_GetDefaultAudioInfo(NULL, &def, 0) == 0 && def.freq > 0)
            want.freq = def.freq;
    }
#endif
    want.format = AUDIO_F32SYS;
    want.channels = 2;
    want.samples = period_frames(want.freq);
    want.callback = qbrt_sdl2_play_queues;
    audio_dev = SDL_OpenAudioDevice(NULL, 0, &want, &have, SDL_AUDIO_ALLOW_FREQUENCY_CHANGE);
    if (!audio_dev) {
        audio_fail("cannot open an audio device");
        SDL_QuitSubSystem(SDL_INIT_AUDIO);
        return 0;
    }
    audio_freq = have.freq;
    log = qbrt_plat_getenv("QBRT_AUDIO_LOG");
    audio_log = log && !strcmp(log, "1");
    SDL_PauseAudioDevice(audio_dev, 0);
    audio = 1;
    return 1;
}

static void log_queue(size_t q) {
    uint64_t now = qbrt_headless_time_ns();
    if (log_reads == 0) {
        log_t0 = now;
        log_min = log_max = q;
    }
    if (q < log_min)
        log_min = q;
    if (q > log_max)
        log_max = q;
    log_reads++;
    if (now - log_t0 >= 1000000000u) {
        fprintf(stderr, "sdl2: audio queue %.1f to %.1f ms over %lu reads\n", (double)log_min * 1000.0 / audio_freq,
                (double)log_max * 1000.0 / audio_freq, (unsigned long)log_reads);
        fflush(stderr);
        log_reads = 0;
    }
}

/* Each audio operation opens the device if it has not been tried and gives
 * its rate, 0 when there is none (program.c then uses the headless queue). */
void qbrt_sdl2_op_audio_push(void *arg) {
    qbrt_sdl2_audio *a = arg;
    a->rate = audio_ready() ? audio_freq : 0;
    if (a->rate && a->frames) {
        voices_block *made[VOICES_QUEUES] = {0};
        made[VOICES_RAW] = voices_make(a->samples, a->frames);
        queue_blocks(made);
    }
}

void qbrt_sdl2_op_audio_push_voices(void *arg) {
    qbrt_sdl2_audio *a = arg;
    a->rate = audio_ready() ? audio_freq : 0;
    if (a->rate) {
        voices_block *made[VOICES_QUEUES] = {0};
        for (int v = 0; v < QBRT_AUDIO_VOICES; v++)
            made[v] = voices_make(a->voices[v].samples, a->voices[v].frames);
        queue_blocks(made);
    }
}

void qbrt_sdl2_op_audio_rate(void *arg) {
    qbrt_sdl2_audio *a = arg;
    a->rate = audio_ready() ? audio_freq : 0;
}

void qbrt_sdl2_op_audio_queued(void *arg) {
    qbrt_sdl2_audio *a = arg;
    a->rate = audio_ready() ? audio_freq : 0;
    if (!a->rate)
        return;
    SDL_LockAudioDevice(audio_dev);
    a->frames = queues.frames[VOICES_RAW];
    SDL_UnlockAudioDevice(audio_dev);
    if (audio_log)
        log_queue(a->frames);
}

void qbrt_sdl2_op_shutdown(void *unused) {
    (void)unused;
    destroy_window();
    if (audio == 1) {
        SDL_CloseAudioDevice(audio_dev); /* the callback has ended when it returns */
        for (int q = 0; q < VOICES_QUEUES; q++)
            voices_free(queues.head[q]);
        voices_free(queues.used);
        memset(&queues, 0, sizeof queues);
    }
    qbrt_sdl2_pads_shutdown();
    if (qbrt_sdl2_video == 1 || qbrt_sdl2_clipboard == 1 || audio == 1)
        SDL_Quit();
    qbrt_sdl2_video = -1;
    qbrt_sdl2_clipboard = -1;
    audio = -1;
}
