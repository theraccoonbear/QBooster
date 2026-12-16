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
 * own size; with $RESIZE:STRETCH it opens at the largest whole multiple of the
 * screen that fits in three quarters of the desktop, can be resized, and the
 * screen is stretched to fill it. _FULLSCREEN _STRETCH stretches to the whole
 * desktop, _FULLSCREEN _SQUAREPIXELS keeps the aspect ratio with black bars,
 * _SMOOTH filters. A full-screen request takes effect at the next presented
 * frame, as libqb applies it in its display callback.
 *
 * Closing the window ends the program as SYSTEM does, unless the program has
 * called _EXIT, which then reports it. Game controllers come from SDL's
 * joystick API (pads.c). Keyboard and mouse (#55) and audio (#57) are still
 * the headless backend's: no input, and a 48000 Hz device whose samples are
 * dropped.
 *
 * When SDL cannot start video or open the window, the backend writes one line
 * to stderr and goes on without a window; with QBRT_WINDOW_REQUIRED=1 it
 * exits with status 1 instead, which CI uses so that a fallback cannot pass
 * unnoticed. SDL_VIDEODRIVER=dummy runs the window code with no display.
 */
#define SDL_MAIN_HANDLED
#include <SDL.h>

#include "../../platform.h"
#include "../../core/qbrt.h"
#include "layer.h"
#include "pads.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* How often the window's events are read while the program runs without
 * presenting (TIMER, _DELAY, _LIMIT). */
#define PUMP_NS 4000000u
/* The shortest interval between two automatically displayed frames. */
#define AUTO_NS 16000000u

static int video;        /* 1 initialised, -1 failed, 0 not tried */
static SDL_Window *win;
static SDL_Renderer *ren;
static SDL_Texture *tex;
static int tex_w, tex_h;
static int resize_stretch;
static int fs_mode;      /* full-screen mode in effect: 0, 1 or 2 */
static int fs_request = -1, fs_smooth;
static int exit_blocked, exit_value;
static uint64_t last_pump, last_show;

static void video_fail(const char *what) {
    const char *req = qbrt_plat_getenv("QBRT_WINDOW_REQUIRED");
    if (req && !strcmp(req, "1")) {
        fprintf(stderr, "sdl2: %s: %s\n", what, SDL_GetError());
        exit(1);
    }
    fprintf(stderr, "sdl2: %s: %s; running without a window\n", what, SDL_GetError());
    fflush(stderr);
    video = -1;
}

static int video_ready(void) {
    if (video == 0) {
        SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
        SDL_SetMainReady();
        if (SDL_InitSubSystem(SDL_INIT_VIDEO) != 0)
            video_fail("cannot start video");
        else
            video = 1;
    }
    return video == 1;
}

static const char *window_title(void) {
    const char *p = qbrt_plat_argc() > 0 ? qbrt_plat_argv(0) : NULL;
    const char *s;
    if (!p || !*p)
        return "";
    s = strrchr(p, '/');
    return s ? s + 1 : p;
}

/* The window size for a w x h screen when not full screen. */
static void window_size(int w, int h, int *ww, int *wh) {
    int k = 1;
    SDL_Rect r;
    if (resize_stretch && SDL_GetDisplayUsableBounds(0, &r) == 0) {
        int kx = r.w * 3 / 4 / w, ky = r.h * 3 / 4 / h;
        k = kx < ky ? kx : ky;
        if (k < 1)
            k = 1;
    }
    *ww = w * k;
    *wh = h * k;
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
    int ww, wh;
    if (!video_ready())
        return 0;
    if (!win) {
        window_size(w, h, &ww, &wh);
        win = SDL_CreateWindow(window_title(), SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, ww, wh,
                               resize_stretch ? SDL_WINDOW_RESIZABLE : 0);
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
    } else if ((w != tex_w || h != tex_h) && fs_mode == 0) {
        window_size(w, h, &ww, &wh);
        SDL_SetWindowSize(win, ww, wh);
    }
    if (!tex || w != tex_w || h != tex_h) {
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

static void apply_fullscreen(void) {
    int req = fs_request;
    if (req < 0)
        return;
    fs_request = -1;
    if (SDL_SetWindowFullscreen(win, req ? SDL_WINDOW_FULLSCREEN_DESKTOP : 0) != 0)
        return;
    if (req == 0 && fs_mode != 0) {
        int ww, wh;
        window_size(tex_w, tex_h, &ww, &wh);
        SDL_SetWindowSize(win, ww, wh);
    }
    fs_mode = req;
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
        } else if (fs_mode == 1 || resize_stretch) {
            d.w = ow;
            d.h = oh;
        }
    }
#if SDL_VERSION_ATLEAST(2, 0, 12)
    SDL_SetTextureScaleMode(tex, fs_mode && fs_smooth ? SDL_ScaleModeLinear : SDL_ScaleModeNearest);
#endif
    SDL_SetRenderDrawColor(ren, 0, 0, 0, 255);
    SDL_RenderClear(ren);
    SDL_RenderCopy(ren, tex, NULL, &d);
    SDL_RenderPresent(ren);
}

static void close_request(void) {
    if (!exit_blocked)
        qbrt_system(0);
    exit_value |= 1;
}

static void show(const uint32_t *bgra, int w, int h);

/* Reads the window's events; joystick events go to pads.c. Keyboard and
 * mouse events wait for #55. */
static void pump(void) {
    SDL_Event e;
    if (video != 1)
        return;
    while (SDL_PollEvent(&e)) {
        if (e.type == SDL_QUIT) {
            close_request();
        } else if (e.type == SDL_WINDOWEVENT) {
            if (e.window.event == SDL_WINDOWEVENT_EXPOSED || e.window.event == SDL_WINDOWEVENT_SIZE_CHANGED)
                render();
        } else {
            qbrt_sdl2_pad_event(&e);
        }
    }
}

/* Automatic display: the display page, at most once every AUTO_NS, while
 * _AUTODISPLAY is on and the program has a shown window. Only the window
 * gets these frames, not the headless frame output. */
static void auto_display(uint64_t now) {
    const uint32_t *px;
    int w, h, autodisp;
    if (video < 0 || now - last_show < AUTO_NS)
        return;
    if (qbrt_gfx_window_page(&px, &w, &h, &autodisp) && autodisp)
        show(px, w, h);
}

void qbrt_sdl2_pump_input(void) {
    SDL_Event e;
    if (video == 1) {
        pump();
        return;
    }
    while (SDL_PollEvent(&e))
        qbrt_sdl2_pad_event(&e);
}

static void pump_if_due(uint64_t now) {
    if (video < 0 || now - last_pump < PUMP_NS)
        return;
    last_pump = now;
    auto_display(now);
    pump();
}

static void show(const uint32_t *bgra, int w, int h) {
    if (w <= 0 || h <= 0 || !window_for(w, h))
        return;
    SDL_UpdateTexture(tex, NULL, bgra, w * 4);
    apply_fullscreen();
    render();
    last_show = qbrt_headless_time_ns();
}

/* A $CONSOLE:ONLY program can present a 32-bit screen too, but it has no
 * window to show it in. */
void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    const uint32_t *px;
    int pw, ph, autodisp;
    qbrt_headless_present_frame(bgra, w, h);
    if (!qbrt_gfx_window_page(&px, &pw, &ph, &autodisp))
        return;
    show(bgra, w, h);
    pump();
}

void qbrt_plat_window_show(void) {
}

void qbrt_plat_window_resize_stretch(void) {
    resize_stretch = 1;
}

void qbrt_plat_fullscreen_request(int mode, int smooth) {
    fs_request = mode;
    fs_smooth = smooth;
}

int qbrt_plat_fullscreen_mode(void) {
    return fs_mode;
}

int qbrt_plat_exit_requests(void) {
    int x;
    exit_blocked = 1;
    pump();
    x = exit_value;
    exit_value = 0;
    return x;
}

uint64_t qbrt_plat_time_ns(void) {
    uint64_t now = qbrt_headless_time_ns();
    pump_if_due(now);
    return now;
}

void qbrt_plat_sleep_ns(uint64_t ns) {
    uint64_t end, now;
    if (video < 0) {
        qbrt_headless_sleep_ns(ns);
        return;
    }
    end = qbrt_headless_time_ns() + ns;
    for (now = qbrt_headless_time_ns(); now < end; now = qbrt_headless_time_ns()) {
        last_pump = now;
        auto_display(now);
        pump();
        qbrt_headless_sleep_ns(end - now < PUMP_NS ? end - now : PUMP_NS);
    }
}

void qbrt_plat_shutdown(void) {
    destroy_window();
    qbrt_sdl2_pads_shutdown();
    if (video == 1)
        SDL_Quit();
    video = -1;
    qbrt_headless_shutdown();
}
