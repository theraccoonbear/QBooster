/*
 * The sdl2 backend is the headless backend with a window layered over it
 * (docs/adr/1054-*.md). The Makefile compiles runtime/backends/headless/
 * headless.c a second time with this file included first and
 * QBRT_SDL2_LAYER defined, which renames the platform calls the window layer
 * replaces; program.c defines those calls and reaches the headless versions
 * under the names below (sdl2.c and pads.c do the SDL work for it, see the
 * end of this file). Everything else (console text, files, time, frame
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
#define qbrt_plat_present_window qbrt_headless_present_window
#define qbrt_plat_time_ns qbrt_headless_time_ns
#define qbrt_plat_sleep_ns qbrt_headless_sleep_ns
#define qbrt_plat_window_show qbrt_headless_window_show
#define qbrt_plat_window_title qbrt_headless_window_title
#define qbrt_plat_window_icon qbrt_headless_window_icon
#define qbrt_plat_window_move qbrt_headless_window_move
#define qbrt_plat_window_minimise qbrt_headless_window_minimise
#define qbrt_plat_clipboard_set_text qbrt_headless_clipboard_set_text
#define qbrt_plat_clipboard_text qbrt_headless_clipboard_text
#define qbrt_plat_window_resize qbrt_headless_window_resize
#define qbrt_plat_window_size qbrt_headless_window_size
#define qbrt_plat_window_enlarge qbrt_headless_window_enlarge
#define qbrt_plat_fullscreen_request qbrt_headless_fullscreen_request
#define qbrt_plat_fullscreen_mode qbrt_headless_fullscreen_mode
#define qbrt_plat_desktop_size qbrt_headless_desktop_size
#define qbrt_plat_exit_requests qbrt_headless_exit_requests
#define qbrt_plat_dialog_start qbrt_headless_dialog_start
#define qbrt_plat_dialog_poll qbrt_headless_dialog_poll
#define qbrt_plat_poll_input qbrt_headless_poll_input
#define qbrt_plat_key_can_arrive qbrt_headless_key_can_arrive
#define qbrt_plat_screen_place qbrt_headless_screen_place
#define qbrt_plat_push_audio qbrt_headless_push_audio
#define qbrt_plat_audio_rate qbrt_headless_audio_rate
#define qbrt_plat_audio_queued qbrt_headless_audio_queued
#define qbrt_plat_audio_live qbrt_headless_audio_live
#define qbrt_plat_push_voices qbrt_headless_push_voices
#define qbrt_plat_pad_poll qbrt_headless_pad_poll
#ifdef QBRT_BROWSER_LAYER
/* a page's console input is typed into it (docs/adr/1830-*.md): browser.c answers these itself */
#define qbrt_plat_console_line_ready qbrt_headless_console_line_ready
#define qbrt_plat_console_read_line qbrt_headless_console_read_line
/* a page may serve SHELL (docs/adr/1711-*.md) */
#define qbrt_plat_shell qbrt_headless_shell
#define qbrt_plat_shell_pending qbrt_headless_shell_pending
#define qbrt_plat_shell_nowait qbrt_headless_shell_nowait
/* a page's kept directories are separate mounts: browser.c renames between them */
#define qbrt_plat_rename qbrt_headless_rename
#endif
#else
void qbrt_headless_shutdown(void);
int qbrt_headless_poll_input(qbrt_input_event *ev);
int qbrt_headless_key_can_arrive(void);
int qbrt_headless_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale);
void qbrt_headless_present_frame(const uint32_t *bgra, int w, int h);
void qbrt_headless_present_window(const uint32_t *bgra, int w, int h);
uint64_t qbrt_headless_time_ns(void);
void qbrt_headless_sleep_ns(uint64_t ns);
size_t qbrt_headless_push_audio(const float *samples, size_t frames, int rate);
int qbrt_headless_audio_rate(void);
size_t qbrt_headless_audio_queued(void);
int qbrt_headless_audio_live(void);
void qbrt_headless_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate);
int qbrt_headless_pad_poll(qbrt_pad_event *ev);
int qbrt_headless_rename(const char *from, const char *to);

/* The two sides of the backend (docs/adr/1222-*.md). program.c defines the
 * platform calls above and runs on the program's context; it includes no
 * SDL header. sdl2.c and pads.c make every SDL call, and only inside the
 * host operations below, which program.c runs through qbrt_host_call: on
 * the host's thread in host-driven mode, at once straight through. */
typedef struct qbrt_sdl2_frame {
    const uint32_t *px;
    int w, h;
    int pump;           /* read the window's events after showing it */
} qbrt_sdl2_frame;
typedef struct qbrt_sdl2_input {
    qbrt_input_event *ev;
    int size_only;      /* in, 1: fetch only a size that waits, without reading the events */
    int got;
} qbrt_sdl2_input;
typedef struct qbrt_sdl2_pad {
    qbrt_pad_event *ev;
    int got;
} qbrt_sdl2_pad;
typedef struct qbrt_sdl2_place {
    int32_t x1, y1;
    float x_scale, y_scale;
    int shown;          /* 0: the window has not drawn the screen yet */
} qbrt_sdl2_place;
typedef struct qbrt_sdl2_audio {
    const float *samples;
    size_t frames;      /* push: in; queued: out */
    const qbrt_plat_voice *voices; /* push_voices: in, QBRT_AUDIO_VOICES of them */
    int rate;           /* rate: out, 0 when there is no device */
} qbrt_sdl2_audio;
typedef struct qbrt_sdl2_fullscreen {
    int mode, smooth;   /* request: in; mode: out */
} qbrt_sdl2_fullscreen;
typedef struct qbrt_sdl2_move {
    int32_t x, y;
    int middle;         /* 1: to the middle of the display, x and y unused */
} qbrt_sdl2_move;
typedef struct qbrt_sdl2_size {
    int w, h;           /* out; op_size: in; op_enlarge: in, the screen's */
    int times;          /* op_enlarge: out */
} qbrt_sdl2_size;
typedef struct qbrt_sdl2_message {
    const qbrt_dialog *d;
    int button;         /* out: a qbrt_dialog_answer's */
} qbrt_sdl2_message;

void qbrt_sdl2_op_show(void *frame);          /* qbrt_sdl2_frame */
void qbrt_sdl2_op_pump(void *unused);         /* read the window's events */
void qbrt_sdl2_op_input(void *input);         /* qbrt_sdl2_input: read the events, fetch one */
void qbrt_sdl2_op_place(void *place);         /* qbrt_sdl2_place */
void qbrt_sdl2_op_title(void *title);         /* _TITLE: a const char * */
void qbrt_sdl2_op_icon(void *frame);          /* _ICON: a qbrt_sdl2_frame (px, w, h) */
void qbrt_sdl2_op_move(void *move);           /* _SCREENMOVE: qbrt_sdl2_move */
void qbrt_sdl2_op_minimise(void *unused);     /* _SCREENICON */
void qbrt_sdl2_op_clipboard_set(void *text);  /* _CLIPBOARD$ = text$: a const char * */
void qbrt_sdl2_op_clipboard_get(void *text);  /* _CLIPBOARD$: a char **, out: malloc'ed or NULL */
void qbrt_sdl2_op_resize(void *mode);         /* $RESIZE and _RESIZE, a QBRT_RESIZE_*: an int * */
void qbrt_sdl2_op_size(void *size);           /* qbrt_sdl2_size: the window's size from the runtime */
void qbrt_sdl2_op_enlarge(void *size);        /* qbrt_sdl2_size: qbrt_plat_window_enlarge */
void qbrt_sdl2_op_fullscreen(void *fs);       /* qbrt_sdl2_fullscreen: a request */
void qbrt_sdl2_op_fullscreen_mode(void *fs);  /* qbrt_sdl2_fullscreen: the mode in effect */
void qbrt_sdl2_op_desktop(void *size);        /* qbrt_sdl2_size: the display's size, 0 without video */
void qbrt_sdl2_op_dialogs(void *usable);      /* an int *: 1 when a dialog can be shown */
void qbrt_sdl2_op_message(void *message);     /* _MESSAGEBOX: qbrt_sdl2_message; returns when it is answered */
void qbrt_sdl2_op_audio_push(void *audio);    /* qbrt_sdl2_audio */
void qbrt_sdl2_op_audio_push_voices(void *audio); /* qbrt_sdl2_audio */
void qbrt_sdl2_op_audio_rate(void *audio);    /* qbrt_sdl2_audio */
void qbrt_sdl2_op_audio_queued(void *audio);  /* qbrt_sdl2_audio: rate 0 when there is no device */
void qbrt_sdl2_play_queues(void *unused, unsigned char *out, int bytes); /* the device's callback, on SDL's audio thread */
void qbrt_sdl2_op_pad_poll(void *pad);        /* qbrt_sdl2_pad (pads.c) */
void qbrt_sdl2_op_shutdown(void *unused);

/* The other dialogs, through a tool of the system (dialogs.c, docs/adr/1710-*.md):
 * as qbrt_plat_dialog_start and qbrt_plat_dialog_poll; stop closes one that is open. */
int qbrt_sdl2_tool_start(const qbrt_dialog *d);
int qbrt_sdl2_tool_poll(qbrt_dialog_answer *a);
void qbrt_sdl2_tool_stop(void);
/* 1 before a dialog that is another process, SDL's message box included, 0 after
 * it: its exit status can be read even if the program ignores SIGCHLD. */
void qbrt_sdl2_keep_status(int open);

/* Written by the host operations, read by program.c between them. */
extern int qbrt_sdl2_video;          /* 1 video started, -1 failed or shut down, 0 not tried */
extern int qbrt_sdl2_clipboard;      /* the same for video started by _CLIPBOARD$, with no window */
extern int qbrt_sdl2_resized;        /* a size of the window's waits for qbrt_sdl2_op_input (size_only) */
extern int qbrt_sdl2_closes;         /* close requests not yet taken by program.c */
extern uint64_t qbrt_sdl2_last_show; /* when the window last showed a frame */
#endif
/* QBRT_AUDIO_DRAIN as headless.c read it: 0 never, 1 realtime, -1 unset. */
int qbrt_headless_audio_drain(void);
/* Makes the headless queues drain in real time: the sdl2 backend's fallback
 * when it has no audio device, and beside a device what tells QBRT_AUDIO_WAV
 * where a voice is heard. */
void qbrt_headless_audio_drain_realtime(void);

#endif
