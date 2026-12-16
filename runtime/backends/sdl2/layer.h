/*
 * The sdl2 backend is the headless backend with a window layered over it
 * (docs/adr/1054-*.md). The Makefile compiles runtime/backends/headless/
 * headless.c a second time with this file included first and
 * QBRT_SDL2_LAYER defined, which renames the platform calls the window layer
 * replaces; sdl2.c defines those calls and reaches the headless versions
 * under the names below. Everything else (console text, files, time, frame
 * and WAV output) is the headless code as is. Input is the window's events,
 * then the headless input script (QBRT_INPUT, docs/adr/1055-*.md). The audio
 * calls go to an SDL audio device, or to the headless queue when there is
 * none (docs/adr/1057-*.md). The browser backend (runtime/backends/browser/
 * browser.c, docs/adr/1066-*.md) is layered over headless.c the same way.
 *
 * In headless.c this file is included before any system header, so it
 * includes none itself.
 */
#ifndef QBRT_SDL2_LAYER_H
#define QBRT_SDL2_LAYER_H

#ifdef QBRT_SDL2_LAYER
#define qbrt_plat_shutdown qbrt_headless_shutdown
#define qbrt_plat_present_frame qbrt_headless_present_frame
#define qbrt_plat_time_ns qbrt_headless_time_ns
#define qbrt_plat_sleep_ns qbrt_headless_sleep_ns
#define qbrt_plat_window_show qbrt_headless_window_show
#define qbrt_plat_window_resize_stretch qbrt_headless_window_resize_stretch
#define qbrt_plat_fullscreen_request qbrt_headless_fullscreen_request
#define qbrt_plat_fullscreen_mode qbrt_headless_fullscreen_mode
#define qbrt_plat_exit_requests qbrt_headless_exit_requests
#define qbrt_plat_poll_input qbrt_headless_poll_input
#define qbrt_plat_screen_place qbrt_headless_screen_place
#define qbrt_plat_push_audio qbrt_headless_push_audio
#define qbrt_plat_audio_rate qbrt_headless_audio_rate
#define qbrt_plat_audio_queued qbrt_headless_audio_queued
#define qbrt_plat_pad_poll qbrt_headless_pad_poll
#ifdef QBRT_BROWSER_LAYER
/* a page has no console input: browser.c answers these itself */
#define qbrt_plat_console_line_ready qbrt_headless_console_line_ready
#define qbrt_plat_console_read_line qbrt_headless_console_read_line
#endif
#else
void qbrt_headless_shutdown(void);
int qbrt_headless_poll_input(qbrt_input_event *ev);
int qbrt_headless_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale);
void qbrt_headless_present_frame(const uint32_t *bgra, int w, int h);
uint64_t qbrt_headless_time_ns(void);
void qbrt_headless_sleep_ns(uint64_t ns);
size_t qbrt_headless_push_audio(const float *samples, size_t frames, int rate);
int qbrt_headless_audio_rate(void);
size_t qbrt_headless_audio_queued(void);
int qbrt_headless_pad_poll(qbrt_pad_event *ev);
#endif
/* QBRT_AUDIO_DRAIN as headless.c read it: 0 never, 1 realtime, -1 unset. */
int qbrt_headless_audio_drain(void);
/* Makes the headless queue drain in real time (the sdl2 backend's fallback
 * when it has no audio device). */
void qbrt_headless_audio_drain_realtime(void);

#endif
