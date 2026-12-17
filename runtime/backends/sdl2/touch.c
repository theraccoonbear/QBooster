/* Touch controls of the sdl2 backend: the browser's on-screen pad
 * (runtime/backends/browser/touch.js, docs/adr/1071-*.md) drawn with SDL's
 * renderer and driven by its finger events (docs/adr/1072-*.md).
 *
 * The pad is the one SSS knows and the libretro core and the browser report:
 * "Microsoft X-Box 360 pad", vendor 045e, product 028e, 11 buttons and 8
 * axes, numbered as qb64pe numbers that pad under Linux's xpad driver
 * (docs/adr/1056-*.md): buttons 1 A, 2 B, 3 X, 4 Y, 7 Back, 8 Start, axes 1
 * and 2 the left stick; the rest stay at rest. A stick deflection d (-1 to 1)
 * is xpad's raw value round(d * 32767), scaled as libstem scales it
 * (scaled() in pads.c and libretro.c). Like libstem, the pad reports nothing
 * until a value changes.
 *
 * Layout (touch.js's layout(), in density-independent pixels, 160 to the
 * inch): in landscape a column on each side, the stick and Back on the left,
 * the face buttons (Y over A, X left of B) and Start on the right; in
 * portrait a band at the bottom. The screen is placed in the rest. A finger
 * that goes down on a control drives only that control wherever it moves; a
 * button is held while any finger that went down on it is down. A finger
 * that goes down on the rest is the left mouse button there, with a motion
 * to it first; while it is down no other finger moves the mouse. */
#include "touch.h"
#ifdef __SWITCH__
#include "switch_host.h"
#endif

#include <math.h>
#include <stdlib.h>
#include <string.h>

#define NAME "Microsoft X-Box 360 pad"
#define VENDOR 0x045e
#define PRODUCT 0x028e
#define BUTTONS 11
#define AXES 8
#define TOUCH_PAD_ID (1 << 19) /* apart from pads.c's ids, which start at 1 << 20 */
#define MAX_FINGERS 16

enum { C_NONE, C_STICK, C_A, C_B, C_X, C_Y, C_BACK, C_START, C_MOUSE, C_COUNT };
static const int button_of[C_COUNT] = {-1, -1, 0, 1, 2, 3, 6, 7, -1};

typedef struct box {
    int x, y, w, h;
} box;

typedef struct layout {
    box game, stick, ctl[C_COUNT];
    int bd, stick_r;
} layout;

static int on = -1;
static void (*pad_push)(const qbrt_pad_event *, const char *);
static float axes[2];
static int buttons[BUTTONS];
static struct {
    SDL_FingerID id;
    int control;
} fingers[MAX_FINGERS];
static int nfingers;
static int stick_held;
static float origin_x, origin_y; /* the stick's centre while held, window pixels */
static float knob_x, knob_y;     /* its deflection */
static int mouse_held;

int qbrt_sdl2_touch_on(void) {
    if (on < 0) {
        const char *v = getenv("QBRT_TOUCH");
        if (v && !strcmp(v, "1"))
            on = 1;
        else if (v && !strcmp(v, "0"))
            on = 0;
        else
            on = QBRT_SDL2_TOUCH_DEFAULT;
        if (on)
            SDL_SetHint(SDL_HINT_TOUCH_MOUSE_EVENTS, "0");
    }
    return on;
}

static float scaled(int value, int min, int max) {
    return (value - min) / (float)(max - min) * 2.0f - 1.0f;
}

static float stick_axis(float d) {
    long raw = lroundf(d * 32767.0f);
    if (raw < -32768)
        raw = -32768;
    if (raw > 32767)
        raw = 32767;
    return scaled((int)raw, -32768, 32767);
}

void qbrt_sdl2_touch_attach(void (*push)(const qbrt_pad_event *ev, const char *name)) {
    qbrt_pad_event ev;
    if (pad_push || !qbrt_sdl2_touch_on())
        return;
    pad_push = push;
    axes[0] = axes[1] = stick_axis(0.0f);
    memset(&ev, 0, sizeof ev);
    ev.type = QBRT_PAD_ADDED;
    ev.pad = TOUCH_PAD_ID;
    ev.buttons = BUTTONS;
    ev.axes = AXES;
    ev.vendor = VENDOR;
    ev.product = PRODUCT;
    pad_push(&ev, NAME);
}

static void pad_input(int type, int index, float value) {
    qbrt_pad_event ev;
    if (!pad_push)
        return;
    memset(&ev, 0, sizeof ev);
    ev.type = type;
    ev.pad = TOUCH_PAD_ID;
    ev.index = index;
    ev.value = value;
    pad_push(&ev, NULL);
}

static void set_button(int i, int down) {
    if (buttons[i] == down)
        return;
    buttons[i] = down;
    pad_input(QBRT_PAD_BUTTON, i, down ? 1.0f : 0.0f);
}

static void set_stick(float dx, float dy) {
    float v[2];
    int i;
    v[0] = stick_axis(dx);
    v[1] = stick_axis(dy);
    for (i = 0; i < 2; i++)
        if (axes[i] != v[i]) {
            axes[i] = v[i];
            pad_input(QBRT_PAD_AXIS, i, v[i]);
        }
}

#ifdef __SWITCH__
/* On the Switch the controls take their place only in handheld mode and
 * once the screen has been touched there, so Joy-Cons play on the whole
 * screen (docs/adr/1383-*.md); docking hides them again and lets go of
 * whatever they held. */
static int revealed;

static int shown(void) {
    if (revealed && !qbrt_switch_handheld()) {
        int i;
        revealed = 0;
        nfingers = 0;
        stick_held = 0;
        mouse_held = 0;
        knob_x = knob_y = 0.0f;
        set_stick(0.0f, 0.0f);
        for (i = 0; i < BUTTONS; i++)
            set_button(i, 0);
    }
    return qbrt_sdl2_touch_on() && revealed;
}
#else
static int shown(void) {
    return qbrt_sdl2_touch_on();
}
#endif

/* Pixels per density-independent pixel, in a window ow pixels wide. */
static float density(int ow) {
    float ddpi;
#ifdef __SWITCH__
    /* SDL's Switch port gives no DPI. The window is shown on the handheld
     * screen, 1280 pixels wide at about 237 dpi (6.2 inches across). */
    return (float)ow / 1280.0f * (237.0f / 160.0f);
#else
    (void)ow;
#endif
    if (SDL_GetDisplayDPI(0, &ddpi, NULL, NULL) == 0 && ddpi > 160.0f)
        return ddpi / 160.0f;
    return 1.0f;
}

static int clampi(int v, int lo, int hi) {
    return v < lo ? lo : v > hi ? hi : v;
}

static layout lay(int ow, int oh) {
    layout L;
    float k = density(ow);
    int dw = (int)lroundf((float)ow / k), dh = (int)lroundf((float)oh / k);
    int bd = clampi((int)lroundf((float)(dw < dh ? dw : dh) * 0.16f), 44, 76);
    int gap = (int)lroundf((float)bd * 0.15f);
    int sw = (int)lroundf((float)bd * 1.2f), sh = (int)lroundf((float)bd * 0.55f);
    box left, right;
    int top, room, fd, s, cx, cy;
    memset(&L, 0, sizeof L);
    if (dw > dh) {
        int cw = 3 * bd + 4 * gap;
        if (cw > dw * 3 / 10)
            cw = dw * 3 / 10;
        L.game = (box){cw, 0, dw - 2 * cw, dh};
        left = (box){0, 0, cw, dh};
        right = (box){dw - cw, 0, cw, dh};
    } else {
        int bh = 3 * bd + sh + 5 * gap;
        if (bh > dh * 45 / 100)
            bh = dh * 45 / 100;
        L.game = (box){0, 0, dw, dh - bh};
        left = (box){0, dh - bh, dw / 2, bh};
        right = (box){dw / 2, dh - bh, dw - dw / 2, bh};
    }
    top = 2 * gap + sh;
    L.bd = bd;
    L.stick_r = (int)lroundf((float)bd * 0.9f);
    L.ctl[C_BACK] = (box){left.x + (int)lroundf((float)(left.w - sw) / 2.0f), left.y + gap, sw, sh};
    L.ctl[C_START] = (box){right.x + (int)lroundf((float)(right.w - sw) / 2.0f), right.y + gap, sw, sh};
    L.stick = (box){left.x, left.y + top, left.w, left.h - top};
    room = (right.w < right.h - top ? right.w : right.h - top) - gap;
    fd = (int)floorf((float)room / 2.6f);
    if (fd > bd)
        fd = bd;
    if (fd < 24)
        fd = 24;
    s = (int)lroundf((float)fd * 0.8f);
    cx = right.x + (int)lroundf((float)right.w / 2.0f);
    cy = right.y + top + (int)lroundf((float)(right.h - top) / 2.0f);
    L.ctl[C_Y] = (box){cx - fd / 2, cy - s - fd / 2, fd, fd};
    L.ctl[C_A] = (box){cx - fd / 2, cy + s - fd / 2, fd, fd};
    L.ctl[C_X] = (box){cx - s - fd / 2, cy - fd / 2, fd, fd};
    L.ctl[C_B] = (box){cx + s - fd / 2, cy - fd / 2, fd, fd};
    /* to window pixels */
    {
        box *all[2 + C_COUNT];
        int i, n = 0;
        all[n++] = &L.game;
        all[n++] = &L.stick;
        for (i = C_A; i <= C_START; i++)
            all[n++] = &L.ctl[i];
        for (i = 0; i < n; i++) {
            all[i]->x = (int)lroundf((float)all[i]->x * k);
            all[i]->y = (int)lroundf((float)all[i]->y * k);
            all[i]->w = (int)lroundf((float)all[i]->w * k);
            all[i]->h = (int)lroundf((float)all[i]->h * k);
        }
        L.bd = (int)lroundf((float)L.bd * k);
        L.stick_r = (int)lroundf((float)L.stick_r * k);
    }
    return L;
}

SDL_Rect qbrt_sdl2_touch_game(int ow, int oh) {
    layout L;
    SDL_Rect r = {0, 0, ow, oh};
    if (!shown())
        return r;
    L = lay(ow, oh);
    r.x = L.game.x;
    r.y = L.game.y;
    r.w = L.game.w;
    r.h = L.game.h;
    return r;
}

static int inside(box b, float x, float y) {
    return x >= (float)b.x && x < (float)(b.x + b.w) && y >= (float)b.y && y < (float)(b.y + b.h);
}

static int held(int control) {
    int i;
    for (i = 0; i < nfingers; i++)
        if (fingers[i].control == control)
            return 1;
    return 0;
}

int qbrt_sdl2_touch_event(const SDL_Event *e, int ow, int oh, void (*mouse)(int type, int down, int x, int y)) {
    layout L;
    float x, y;
    int i, c;
    if (!qbrt_sdl2_touch_on() || ow <= 0 || oh <= 0)
        return 0;
    if (e->type != SDL_FINGERDOWN && e->type != SDL_FINGERMOTION && e->type != SDL_FINGERUP)
        return 0;
#ifdef __SWITCH__
    if (!shown()) {
        if (e->type != SDL_FINGERDOWN || !qbrt_switch_handheld())
            return 0;
        revealed = 1;
        return 1;
    }
#endif
    L = lay(ow, oh);
    x = e->tfinger.x * (float)ow;
    y = e->tfinger.y * (float)oh;
    for (i = 0; i < nfingers && fingers[i].id != e->tfinger.fingerId; i++)
        ;
    if (e->type == SDL_FINGERDOWN) {
        if (i < nfingers || nfingers == MAX_FINGERS)
            return 0;
        c = C_NONE;
        if (inside(L.ctl[C_BACK], x, y))
            c = C_BACK;
        else if (inside(L.ctl[C_START], x, y))
            c = C_START;
        else if (inside(L.stick, x, y) && !stick_held)
            c = C_STICK;
        else if (inside(L.game, x, y) && !mouse_held)
            c = C_MOUSE;
        else {
            int k;
            for (k = C_A; k <= C_Y; k++) {
                box b = L.ctl[k];
                float dx = x - ((float)b.x + (float)b.w / 2.0f), dy = y - ((float)b.y + (float)b.h / 2.0f);
                if (dx * dx + dy * dy <= (float)b.w * (float)b.w / 4.0f)
                    c = k;
            }
        }
        if (c == C_NONE)
            return 0;
        fingers[nfingers].id = e->tfinger.fingerId;
        fingers[nfingers++].control = c;
        if (c == C_STICK) {
            stick_held = 1;
            origin_x = x;
            origin_y = y;
            knob_x = knob_y = 0.0f;
            set_stick(0.0f, 0.0f);
        } else if (c == C_MOUSE) {
            mouse_held = 1;
            mouse(QBRT_EV_MOUSE_MOVE, 0, (int)x, (int)y);
            mouse(QBRT_EV_MOUSE_BUTTON, 1, (int)x, (int)y);
        } else {
            set_button(button_of[c], 1);
        }
        return 1;
    }
    if (i == nfingers)
        return 0;
    c = fingers[i].control;
    if (e->type == SDL_FINGERMOTION) {
        if (c == C_STICK) {
            float dx = (x - origin_x) / (float)L.stick_r, dy = (y - origin_y) / (float)L.stick_r;
            float m = sqrtf(dx * dx + dy * dy);
            if (m > 1.0f) {
                dx /= m;
                dy /= m;
            }
            knob_x = dx;
            knob_y = dy;
            set_stick(dx, dy);
            return 1;
        }
        if (c == C_MOUSE)
            mouse(QBRT_EV_MOUSE_MOVE, 0, (int)x, (int)y);
        return 0;
    }
    fingers[i] = fingers[--nfingers];
    if (c == C_STICK) {
        stick_held = 0;
        knob_x = knob_y = 0.0f;
        set_stick(0.0f, 0.0f);
    } else if (c == C_MOUSE) {
        mouse_held = 0;
        mouse(QBRT_EV_MOUSE_BUTTON, 0, (int)x, (int)y);
    } else {
        set_button(button_of[c], held(c));
    }
    return 1;
}

/* A filled circle by a triangle fan. */
static void disc(SDL_Renderer *ren, float cx, float cy, float r, SDL_Color col) {
    enum { N = 40 };
    SDL_Vertex v[N + 1];
    int idx[N * 3], i;
    v[0].position.x = cx;
    v[0].position.y = cy;
    v[0].color = col;
    for (i = 0; i < N; i++) {
        float a = (float)i * 6.2831853f / (float)N;
        v[i + 1].position.x = cx + r * cosf(a);
        v[i + 1].position.y = cy + r * sinf(a);
        v[i + 1].color = col;
        idx[i * 3] = 0;
        idx[i * 3 + 1] = i + 1;
        idx[i * 3 + 2] = (i + 1) % N + 1;
    }
    SDL_RenderGeometry(ren, NULL, v, N + 1, idx, N * 3);
}

static void ring(SDL_Renderer *ren, float cx, float cy, float r, SDL_Color col) {
    enum { N = 40 };
    SDL_FPoint p[N + 1];
    int i;
    for (i = 0; i <= N; i++) {
        float a = (float)i * 6.2831853f / (float)N;
        p[i].x = cx + r * cosf(a);
        p[i].y = cy + r * sinf(a);
    }
    SDL_SetRenderDrawColor(ren, col.r, col.g, col.b, col.a);
    SDL_RenderDrawLinesF(ren, p, N + 1);
}

/* Back (a left-pointing triangle) and Start (a right-pointing one). */
static void small_button(SDL_Renderer *ren, box b, int start, int down) {
    SDL_Color fill = {255, 255, 255, (Uint8)(down ? 90 : 26)}, mark = {255, 255, 255, (Uint8)(down ? 255 : 190)};
    SDL_Rect r = {b.x, b.y, b.w, b.h};
    SDL_Vertex v[3];
    float cx = (float)b.x + (float)b.w / 2.0f, cy = (float)b.y + (float)b.h / 2.0f, s = (float)b.h * 0.25f;
    SDL_SetRenderDrawColor(ren, fill.r, fill.g, fill.b, fill.a);
    SDL_RenderFillRect(ren, &r);
    SDL_SetRenderDrawColor(ren, 255, 255, 255, 115);
    SDL_RenderDrawRect(ren, &r);
    memset(v, 0, sizeof v);
    v[0].position.x = cx + (start ? s : -s);
    v[0].position.y = cy;
    v[1].position.x = cx + (start ? -s : s);
    v[1].position.y = cy - s;
    v[2].position.x = cx + (start ? -s : s);
    v[2].position.y = cy + s;
    v[0].color = v[1].color = v[2].color = mark;
    SDL_RenderGeometry(ren, NULL, v, 3, NULL, 0);
}

void qbrt_sdl2_touch_draw(SDL_Renderer *ren, int ow, int oh) {
    static const SDL_Color face[4] = {{96, 176, 64, 255}, {208, 64, 64, 255}, {64, 112, 208, 255}, {224, 192, 48, 255}};
    layout L;
    int k;
    float cx, cy, r;
    static int logged_w, logged_h;
    if (!shown())
        return;
    L = lay(ow, oh);
    if (ow != logged_w || oh != logged_h) {
        /* where the controls are, for scripts/android-emu-test.sh's taps */
        logged_w = ow;
        logged_h = oh;
        SDL_Log("qbrt: touch controls in %dx%d: stick %d %d %d %d r %d a %d %d b %d %d x %d %d y %d %d back %d %d start %d %d "
                "game %d %d %d %d",
                ow, oh, L.stick.x, L.stick.y, L.stick.w, L.stick.h, L.stick_r, L.ctl[C_A].x + L.ctl[C_A].w / 2,
                L.ctl[C_A].y + L.ctl[C_A].h / 2, L.ctl[C_B].x + L.ctl[C_B].w / 2, L.ctl[C_B].y + L.ctl[C_B].h / 2,
                L.ctl[C_X].x + L.ctl[C_X].w / 2, L.ctl[C_X].y + L.ctl[C_X].h / 2, L.ctl[C_Y].x + L.ctl[C_Y].w / 2,
                L.ctl[C_Y].y + L.ctl[C_Y].h / 2, L.ctl[C_BACK].x + L.ctl[C_BACK].w / 2,
                L.ctl[C_BACK].y + L.ctl[C_BACK].h / 2, L.ctl[C_START].x + L.ctl[C_START].w / 2,
                L.ctl[C_START].y + L.ctl[C_START].h / 2, L.game.x, L.game.y, L.game.w, L.game.h);
    }
    SDL_SetRenderDrawBlendMode(ren, SDL_BLENDMODE_BLEND);
    /* the stick: its base at the zone's centre at rest, else where it was touched */
    cx = stick_held ? origin_x : (float)L.stick.x + (float)L.stick.w / 2.0f;
    cy = stick_held ? origin_y : (float)L.stick.y + (float)L.stick.h / 2.0f;
    r = (float)L.stick_r;
    disc(ren, cx, cy, r, (SDL_Color){255, 255, 255, (Uint8)(stick_held ? 26 : 13)});
    ring(ren, cx, cy, r, (SDL_Color){255, 255, 255, (Uint8)(stick_held ? 77 : 38)});
    disc(ren, cx + knob_x * r, cy + knob_y * r, (float)L.bd * 0.4f,
         (SDL_Color){255, 255, 255, (Uint8)(stick_held ? 90 : 45)});
    for (k = C_A; k <= C_Y; k++) {
        box b = L.ctl[k];
        int down = buttons[button_of[k]];
        SDL_Color c = face[k - C_A];
        float bx = (float)b.x + (float)b.w / 2.0f, by = (float)b.y + (float)b.h / 2.0f;
        c.a = (Uint8)(down ? 200 : 70);
        disc(ren, bx, by, (float)b.w / 2.0f, c);
        ring(ren, bx, by, (float)b.w / 2.0f, (SDL_Color){255, 255, 255, (Uint8)(down ? 230 : 115)});
    }
    small_button(ren, L.ctl[C_BACK], 0, buttons[6]);
    small_button(ren, L.ctl[C_START], 1, buttons[7]);
    SDL_SetRenderDrawBlendMode(ren, SDL_BLENDMODE_NONE);
}
