/*
 * platform.h - the only boundary between the runtime and a host platform.
 *
 * Everything the runtime needs from the outside world goes through these
 * calls. A backend (runtime/backends/<name>/) implements all of them; the
 * runtime core, graphics, sound and math code never include an OS or
 * library header for I/O. Backends planned: headless (tests without a
 * display: frames to PNG, audio to a file, console text to stdout) and
 * sdl2 (the first interactive backend). Later: Emscripten, libretro,
 * mobile, consoles.
 *
 * Execution model (planned, not implemented): the translated BASIC program
 * will run as a coroutine that yields at _DISPLAY, so hosts that own the
 * main loop (web, libretro) can call into it once per frame. Until then the
 * program runs straight through and calls present_frame itself.
 *
 * All names use the provisional runtime prefix; see README.md.
 */
#ifndef QBRT_PLATFORM_H
#define QBRT_PLATFORM_H

#include <stddef.h>
#include <stdint.h>

/* Called once before the program starts; argc/argv are the process's own. */
void qbrt_plat_init(int argc, char **argv);

/* Called once when the program ends; flushes output, releases resources. */
void qbrt_plat_shutdown(void);

/* --- console text (PRINT on a $CONSOLE:ONLY program) -------------------- */

/* Write len bytes of program text output. */
void qbrt_plat_console_write(const char *data, size_t len);

/* Write len bytes of error report text (an unhandled runtime error, a form
 * not implemented), apart from program output: the headless backend writes
 * to stderr, which conformance runs do not compare. Called after
 * qbrt_plat_shutdown(), just before the process exits. */
void qbrt_plat_error_write(const char *data, size_t len);

/* Read up to cap-1 bytes of one input line into buf (NUL-terminated).
 * Returns the number of bytes read, or -1 at end of input. */
long qbrt_plat_console_read_line(char *buf, size_t cap);

/* --- 1. video ------------------------------------------------------------ */

/* Show one finished frame: w*h pixels, 32-bit BGRA (byte order B,G,R,A in
 * memory, i.e. 0xAARRGGBB as a little-endian uint32_t), rows top to bottom,
 * pitch = w*4 bytes. The buffer belongs to the caller and is only read
 * during the call. */
void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h);

/* --- 1b. window ---------------------------------------------------------- */

/* _SCREENSHOW: show the program's window ($SCREENHIDE starts it hidden). */
void qbrt_plat_window_show(void);

/* $RESIZE:STRETCH, called once at startup: the window may be resized and the
 * screen is stretched to fill it. The screen's size does not change. */
void qbrt_plat_window_resize_stretch(void);

/* _FULLSCREEN: ask for mode 0 (a window), 1 (stretched) or 2 (square
 * pixels), smooth 1 for filtered scaling. The backend applies it when it
 * can; until then the runtime reports the request. */
void qbrt_plat_fullscreen_request(int mode, int smooth);
/* The full-screen mode in effect: 0, 1 or 2. */
int qbrt_plat_fullscreen_mode(void);

/* _EXIT: the close requests (window close button and the like) since the
 * last call, 0 when none. Once it has been called the program handles close
 * requests itself, so the backend no longer ends the program on one. */
int qbrt_plat_exit_requests(void);

/* Where the screen is drawn in the window, for _MOUSEX and _MOUSEY: the
 * window pixel of its top-left corner and the window pixels per screen pixel
 * (libqb's environment_2d__screen_x1, _y1, _x_scale, _y_scale). A backend
 * that draws the screen 1:1 at the window's top-left gives 0, 0, 1, 1.
 * Returns 0 while the window has not shown a frame yet (libqb's
 * display_frame_end is still 0 and _MOUSEX and _MOUSEY read -1), else 1. */
int qbrt_plat_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale);

/* --- 2. audio ------------------------------------------------------------ */

/* Queue interleaved stereo float samples in [-1, 1] at the given rate.
 * Returns the number of frames accepted (a backend may accept fewer when
 * its queue is full). */
size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate);

/* The device's sample rate in Hz, or 0 when there is no audio device
 * (_SNDRATE reports it; _SNDRAW then discards its samples). */
int qbrt_plat_audio_rate(void);

/* Frames pushed and not yet played (_SNDRAWLEN reports it in seconds). */
size_t qbrt_plat_audio_queued(void);

/* --- 3. input ------------------------------------------------------------ */

/* The backend reports raw events; the runtime keeps all input state
 * (_KEYHIT queue, _KEYDOWN table, INKEY$ buffer, mouse messages) and owns
 * the key tables, so every backend gives the same codes
 * (runtime/core/qbrt_keys.c, qbrt_mouse.c, docs/adr/1055-*.md).
 *
 * QBRT_EV_KEY: code is the key's USB HID usage ID (keyboard page 7, the
 *   numbering SDL2 scancodes use: 0x04 A, 0x28 Return, 0xE1 left shift...),
 *   value 1 pressed, 0 released. A key held down that repeats is reported
 *   as a release followed by a press. mods is the QBRT_MOD_* state just
 *   before the event (an X11 key event's state), locks included.
 * QBRT_EV_FOCUS: value 0 when the window loses the keyboard focus, 1 when
 *   it gains it.
 * QBRT_EV_MOUSE_MOVE: the pointer moved to window pixel x, y (also outside
 *   the window while a button is held).
 * QBRT_EV_MOUSE_BUTTON: code is the X11 button number (1 left, 2 middle,
 *   3 right, 4 and 5 the wheel up and down, 6 and 7 the wheel left and
 *   right, 8 and 9 the side buttons), value 1 pressed, 0 released, x, y the
 *   pointer's window pixel. A wheel step is a press and a release. */
typedef struct qbrt_input_event {
    int type;    /* QBRT_EV_* */
    int code;
    int value;
    int mods;
    int x, y;
} qbrt_input_event;

enum { QBRT_EV_NONE = 0, QBRT_EV_KEY, QBRT_EV_FOCUS, QBRT_EV_MOUSE_MOVE, QBRT_EV_MOUSE_BUTTON };
enum { QBRT_MOD_SHIFT = 1, QBRT_MOD_CTRL = 2, QBRT_MOD_ALT = 4, QBRT_MOD_CAPS = 8, QBRT_MOD_NUM = 16 };

/* Fetch the next pending input event; returns 0 when there is none. The
 * runtime drains it whenever the program reads input. The headless backend
 * has no input unless QBRT_INPUT names an input script (docs/adr/1055-*.md). */
int qbrt_plat_poll_input(qbrt_input_event *ev);

/* Game controllers (_DEVICES, _DEVICEINPUT, _BUTTON, _AXIS; docs/adr/1056-*.md).
 * The runtime keeps the device table and its event queues; the backend
 * reports each controller and its input as events, which the runtime fetches
 * whenever the program calls a device function. Numbering follows qb64pe on
 * Linux (libstem_gamepad's Gamepad_linux.c): buttons and axes count from 0
 * in the order of their evdev codes, a hat is two axes (x, then y), an axis
 * value is -1 to 1 across the axis's whole range, a button 1 down and 0 up.
 * A controller present at startup is reported before any of its input. */
enum { QBRT_PAD_ADDED = 1, QBRT_PAD_REMOVED, QBRT_PAD_BUTTON, QBRT_PAD_AXIS };

typedef struct qbrt_pad_event {
    int type;          /* QBRT_PAD_* */
    int pad;           /* the backend's id for the controller, never reused */
    int index;         /* QBRT_PAD_BUTTON, QBRT_PAD_AXIS: from 0 */
    float value;       /* QBRT_PAD_BUTTON: 1 down, 0 up; QBRT_PAD_AXIS: -1 to 1 */
    /* QBRT_PAD_ADDED only: */
    const char *name;  /* the device's own name; valid until the next call */
    int buttons, axes; /* how many */
    int vendor, product;
} qbrt_pad_event;

/* Fetch the next controller event; returns 0 when there is none. The
 * headless backend has none unless QBRT_PADS names an event script. */
int qbrt_plat_pad_poll(qbrt_pad_event *ev);

/* --- 4. storage (settings files and similar small files) ---------------- */

/* Read a whole named file into a malloc'd buffer; returns NULL if absent.
 * Names are relative to a per-program storage area the backend chooses. */
void *qbrt_plat_storage_read(const char *name, size_t *len);

/* Replace a named file with len bytes; returns 0 on success. */
int qbrt_plat_storage_write(const char *name, const void *data, size_t len);

/* --- 5. http (optional) ---------------------------------------------------
 *
 * Requests run in the background and the program polls them; no call
 * blocks. HTTP is a build option, separate from the video backend
 * (runtime/backends/http/, docs/adr/1059-*.md): the default build has
 * none, and then qbrt_plat_http_available() returns 0 and no other call
 * here is made. A transfer's result uses libcurl's CURLcode numbering
 * (0 = complete, 22 = HTTP error with fail_on_error, 28 = timed out, ...),
 * which is what the curl_qb64 library reports to the program. */

/* Receives each piece of a response as it arrives: body bytes, or one
 * header line (status line included, with its CR LF). */
typedef void (*qbrt_http_sink)(void *ctx, const char *data, size_t len);

typedef struct qbrt_http_request {
    const char *url;
    const char *const *headers; /* "Name: value" lines, added to the request */
    int n_headers;
    const char *post_body;      /* non-NULL: POST these bytes; NULL: GET */
    size_t post_len;
    long timeout_s;             /* limit on the whole transfer; 0 = none */
    int follow_redirects;
    int fail_on_error;          /* a status >= 400 ends it with result 22 */
    qbrt_http_sink on_body;     /* called only from qbrt_plat_http_poll */
    qbrt_http_sink on_header;
    void *ctx;
} qbrt_http_request;

/* 1 if this build can make HTTP requests, else 0. */
int qbrt_plat_http_available(void);

/* Start a request; returns a handle >= 0, or -1 if it cannot be started.
 * The request and everything it points to stay valid until
 * qbrt_plat_http_end(). */
int qbrt_plat_http_start(const qbrt_http_request *req);

/* Advance every running request without blocking, then report this one:
 * 0 = still running; 1 = done, with *result (CURLcode numbering) and
 * *status (the last HTTP status received, 0 if none) set. */
int qbrt_plat_http_poll(int handle, int *result, long *status);

/* Stop the request if it is still running and release the handle. */
void qbrt_plat_http_end(int handle);

/* The text for a result code; NULL if there is none. */
const char *qbrt_plat_http_strerror(int result);

/* --- 6. time ------------------------------------------------------------- */

/* Monotonic time in nanoseconds since an arbitrary origin. */
uint64_t qbrt_plat_time_ns(void);

/* Block for at least ns nanoseconds of the monotonic clock (_DELAY). */
void qbrt_plat_sleep_ns(uint64_t ns);

/* Wall-clock local time, broken down (for TIME$/DATE$). */
void qbrt_plat_local_time(int *year, int *month, int *day,
                          int *hour, int *minute, int *second);

/* Milliseconds since local midnight (TIMER). */
uint32_t qbrt_plat_millis_since_midnight(void);

/* --- 7. files (OPEN and the file statements) ------------------------------ */

/* Open flags. A file opened with QBRT_FILE_APPEND writes at its end. */
enum {
    QBRT_FILE_READ = 1,
    QBRT_FILE_WRITE = 2,
    QBRT_FILE_CREATE = 4,   /* create it if it does not exist */
    QBRT_FILE_TRUNCATE = 8,
    QBRT_FILE_APPEND = 16
};

/* Errors returned by the calls below (negative). */
enum {
    QBRT_PE_NOT_FOUND = -1,
    QBRT_PE_EXISTS = -2,
    QBRT_PE_ACCESS = -3,
    QBRT_PE_OTHER = -4,
    QBRT_PE_NOT_EMPTY = -5  /* qbrt_plat_rmdir only */
};

/* Returns a handle >= 0, or a QBRT_PE_* error. */
int qbrt_plat_file_open(const char *path, int flags);
void qbrt_plat_file_close(int handle);
/* Read up to len bytes at byte offset pos (pos < 0: the current position).
 * Returns the number of bytes read, or a QBRT_PE_* error. */
long qbrt_plat_file_read(int handle, int64_t pos, void *buf, size_t len);
/* Write len bytes at pos (pos < 0: the current position). 0 or an error. */
int qbrt_plat_file_write(int handle, int64_t pos, const void *buf, size_t len);
/* Size in bytes, or a QBRT_PE_* error. */
int64_t qbrt_plat_file_size(int handle);

/* 0 nothing there, 1 a regular file, 2 a directory, 3 something else. */
int qbrt_plat_path_kind(const char *path);
/* Delete a file: 0 or a QBRT_PE_* error. */
int qbrt_plat_remove(const char *path);
/* Create a directory: 0 or a QBRT_PE_* error (QBRT_PE_EXISTS if it exists). */
int qbrt_plat_mkdir(const char *path);
/* Remove an empty directory: 0, QBRT_PE_NOT_EMPTY if it has entries, or another QBRT_PE_* error. */
int qbrt_plat_rmdir(const char *path);
/* Directory listing: open returns NULL if dir cannot be read; next returns
 * the next entry name (no "." or ".."), or NULL at the end. */
void *qbrt_plat_dir_open(const char *dir);
const char *qbrt_plat_dir_next(void *dir);
void qbrt_plat_dir_close(void *dir);

/* --- 8. process environment ------------------------------------------------ */

/* Command-line arguments; argument 0 is the program's absolute path. */
int qbrt_plat_argc(void);
const char *qbrt_plat_argv(int i);
/* Environment variables: NULL if unset; value NULL removes the variable. */
const char *qbrt_plat_getenv(const char *name);
int qbrt_plat_setenv(const char *name, const char *value);
/* Current directory into buf (NUL-terminated); 0 on success. */
int qbrt_plat_getcwd(char *buf, size_t cap);
/* Make path the current directory; 0 on success. */
int qbrt_plat_chdir(const char *path);

#endif
