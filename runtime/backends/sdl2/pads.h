/*
 * sdl2 backend: the calls between sdl2.c, which reads SDL's events, and
 * pads.c, which turns joystick events into controller events.
 */
#ifndef QBRT_SDL2_PADS_H
#define QBRT_SDL2_PADS_H

/* pads.c: one SDL event; anything but a joystick event is ignored. */
void qbrt_sdl2_pad_event(const SDL_Event *e);
/* pads.c: close the joysticks (qbrt_plat_shutdown). */
void qbrt_sdl2_pads_shutdown(void);
/* sdl2.c: read SDL's pending events now, with or without a window. */
void qbrt_sdl2_pump_input(void);

#endif
