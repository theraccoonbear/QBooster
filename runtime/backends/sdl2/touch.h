/* Touch controls of the sdl2 backend (docs/adr/1071-*.md, docs/adr/1072-*.md):
 * an on-screen Xbox 360 pad beside the screen, drawn into the window and
 * driven by SDL's finger events, reported as a game controller; a finger on
 * the screen itself is the left mouse button. On by default on mobile;
 * QBRT_TOUCH=1 or 0 turns them on or off on any platform. Every call is made
 * on the thread that makes the backend's SDL calls (docs/adr/1222-*.md). */
#ifndef QBRT_SDL2_TOUCH_H
#define QBRT_SDL2_TOUCH_H

#include "SDL.h"

#ifdef __APPLE__
#include <TargetConditionals.h>
#endif

/* Android, iOS, the Switch and the Vita: the window is the whole screen and
 * stays so, the screen keeps its aspect ratio in it, and the touch controls
 * are on by default (docs/adr/1072-*.md; on the Switch, shown in handheld
 * mode once the screen is touched, docs/adr/1383-*.md). The Vita has
 * buttons of its own, so its controls are off by default and a finger on
 * its front screen is the left mouse button as SDL gives it
 * (docs/adr/1442-*.md). */
#if defined(__ANDROID__) || (defined(__APPLE__) && TARGET_OS_IPHONE) || defined(__SWITCH__) || defined(__vita__)
#define QBRT_SDL2_MOBILE 1
#else
#define QBRT_SDL2_MOBILE 0
#endif
#ifdef __vita__
#define QBRT_SDL2_TOUCH_DEFAULT 0
#else
#define QBRT_SDL2_TOUCH_DEFAULT QBRT_SDL2_MOBILE
#endif

#include "../../platform.h"

/* 1 when the controls are on. */
int qbrt_sdl2_touch_on(void);

/* Adds the virtual pad through push, once (pads.c, when the joystick
 * subsystem starts). */
void qbrt_sdl2_touch_attach(void (*push)(const qbrt_pad_event *ev, const char *name));

/* The part of an ow x oh window the screen is placed in, beside the controls. */
SDL_Rect qbrt_sdl2_touch_game(int ow, int oh);

/* Draws the controls into an ow x oh window, over what is there. */
void qbrt_sdl2_touch_draw(SDL_Renderer *ren, int ow, int oh);

/* Handles a finger event in an ow x oh window; mouse(type, down, x, y) gets
 * the mouse events a finger on the screen gives (type QBRT_EV_MOUSE_MOVE or
 * QBRT_EV_MOUSE_BUTTON, the left button). Returns 1 when the controls'
 * look changed and the window should be drawn again. */
int qbrt_sdl2_touch_event(const SDL_Event *e, int ow, int oh, void (*mouse)(int type, int down, int x, int y));

#endif
