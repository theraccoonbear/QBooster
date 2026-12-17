/* What the sdl2 backend's host side asks of the Nintendo Switch (make
 * TARGET=switch BACKEND=sdl2, docs/adr/1383-*.md). switch_main.c defines
 * these over libnx; they are called on the host's thread only. */
#ifndef QBRT_SDL2_SWITCH_HOST_H
#define QBRT_SDL2_SWITCH_HOST_H

/* 1 while the console is in handheld mode (its own screen), 0 docked. */
int qbrt_switch_handheld(void);

/* 1 when a controller is attached in SDL's joystick slot index (0 to 7:
 * slot 0 is player 1 or the Joy-Cons on the console, slot k player k + 1). */
int qbrt_switch_pad_connected(int index);

/* 1 once after the app gained or lost the focus (the HOME menu, an overlay),
 * with *in_focus set to 1 when it has it. */
int qbrt_switch_focus_changed(int *in_focus);

#endif
