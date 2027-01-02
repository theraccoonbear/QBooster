/*
 * The libretro backend is the headless backend with a libretro core layered
 * over it (docs/adr/1069-*.md), as the sdl2 backend layers a window
 * (docs/adr/1054-*.md). The Makefile compiles runtime/backends/headless/
 * headless.c a second time with this file included first and
 * QBRT_LIBRETRO_LAYER defined, which renames the platform calls the core
 * replaces; libretro.c defines those calls and reaches the headless versions
 * under the names below. Everything else (console text, files, time, frame
 * and WAV output, the input and controller scripts) is the headless code as
 * is.
 *
 * In headless.c this file is included before any system header, so it
 * includes none itself.
 */
#ifndef QBRT_LIBRETRO_LAYER_H
#define QBRT_LIBRETRO_LAYER_H

#ifdef QBRT_LIBRETRO_LAYER
#define qbrt_plat_init qbrt_headless_init
#define qbrt_plat_present_frame qbrt_headless_present_frame
#define qbrt_plat_present_window qbrt_headless_present_window
#define qbrt_plat_time_ns qbrt_headless_time_ns
#define qbrt_plat_sleep_ns qbrt_headless_sleep_ns
#define qbrt_plat_console_read_line qbrt_headless_console_read_line
#define qbrt_plat_console_line_ready qbrt_headless_console_line_ready
#define qbrt_plat_screen_place qbrt_headless_screen_place
#define qbrt_plat_poll_input qbrt_headless_poll_input
#define qbrt_plat_key_can_arrive qbrt_headless_key_can_arrive
#define qbrt_plat_pad_poll qbrt_headless_pad_poll
#define qbrt_plat_push_audio qbrt_headless_push_audio
#define qbrt_plat_audio_rate qbrt_headless_audio_rate
#define qbrt_plat_audio_queued qbrt_headless_audio_queued
#define qbrt_plat_audio_live qbrt_headless_audio_live
#define qbrt_plat_push_voices qbrt_headless_push_voices
#define qbrt_plat_argv qbrt_headless_argv
#else
void qbrt_headless_init(int argc, char **argv);
void qbrt_headless_present_frame(const uint32_t *bgra, int w, int h);
void qbrt_headless_present_window(const uint32_t *bgra, int w, int h);
uint64_t qbrt_headless_time_ns(void);
void qbrt_headless_sleep_ns(uint64_t ns);
int qbrt_headless_poll_input(qbrt_input_event *ev);
int qbrt_headless_key_can_arrive(void);
int qbrt_headless_pad_poll(qbrt_pad_event *ev);
size_t qbrt_headless_push_audio(const float *samples, size_t frames, int rate);
void qbrt_headless_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate);
void qbrt_headless_audio_drain_realtime(void);
const char *qbrt_headless_argv(int i);
#endif

#endif
