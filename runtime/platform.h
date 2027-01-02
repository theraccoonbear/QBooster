/*
 * platform.h - the only boundary between the runtime and a host platform.
 *
 * Everything the runtime needs from the outside world goes through these
 * calls. A backend (runtime/backends/<name>/) implements all of them; the
 * runtime core, graphics, sound and math code never include an OS or
 * library header for I/O. Backends planned: headless (tests without a
 * display: frames to PNG, audio to a file, console text to stdout) and
 * sdl2 (the first interactive backend). make TARGET=wasm builds the
 * headless backend for Emscripten under node. Later: the browser, libretro,
 * mobile, consoles.
 *
 * Execution model (docs/adr/1062-*.md): by default the program runs straight
 * through and calls present_frame itself. In host-driven mode (section 9)
 * the host owns the loop and steps the program, which yields at _DISPLAY,
 * at its waits and, once the poll budget has passed, at its input and time
 * reads; the generated C is the same in both modes.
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
 * Returns the number of bytes read, or -1 at end of input. Blocks until a
 * whole line, cap-1 bytes or the end of input are there. */
long qbrt_plat_console_read_line(char *buf, size_t cap);

/* 1 when qbrt_plat_console_read_line would return without blocking: a whole
 * line, the end of input or a read error is there; else 0. Waits at most
 * about wait_ns for that (0: does not wait). Program output written so far
 * is flushed first, so a prompt shows while the host waits. Host-driven
 * waits for a line of input use it (section 9, docs/adr/1223-*.md). */
int qbrt_plat_console_line_ready(uint64_t wait_ns);

/* --- 1. video ------------------------------------------------------------ */

/* Show one finished frame: w*h pixels, 32-bit BGRA (byte order B,G,R,A in
 * memory, i.e. 0xAARRGGBB as a little-endian uint32_t), rows top to bottom,
 * pitch = w*4 bytes. The buffer belongs to the caller and is only read
 * during the call. */
void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h);

/* The same for a window only: a _DISPLAY frame of a text page, drawn with the
 * cursor and flash phases of the clock (ADR-1655), so it is no frame file of
 * the headless output. A backend with no window does nothing. */
void qbrt_plat_present_window(const uint32_t *bgra, int w, int h);

/* --- 1b. window ---------------------------------------------------------- */

/* _SCREENSHOW: show the program's window ($SCREENHIDE starts it hidden). */
void qbrt_plat_window_show(void);

/* _TITLE: the window's title, a NUL-terminated string of the program's bytes
 * (UTF-8 for the backends that show it), cut at its first NUL. The runtime
 * keeps the text for _TITLE$; a backend with no window does nothing, and one
 * with a window not yet open uses the last title when it opens it. */
void qbrt_plat_window_title(const char *title);

/* _ICON: the window's icon, w by h pixels of 0xAARRGGBB, rows top to bottom,
 * read only during the call (the backend keeps its own copy). A backend with
 * no window does nothing, and one with a window not yet open uses the last
 * icon when it opens it. */
void qbrt_plat_window_icon(const uint32_t *bgra, int w, int h);

/* _SCREENMOVE: the window's top left corner to x, y on the desktop, or with
 * middle 1 (x and y unused) the window to the middle of the display. A backend
 * whose window has no place of its own does nothing, and one with a window
 * not yet open opens it at the last place asked for. */
void qbrt_plat_window_move(int32_t x, int32_t y, int middle);
/* _SCREENICON: minimise the window; the same rules. */
void qbrt_plat_window_minimise(void);

/* _CLIPBOARD$ = text$: the system clipboard takes text, NUL-terminated. The
 * bytes are the program's own and may not be UTF-8; a backend whose system
 * takes only Unicode text empties the clipboard for a text that is not.
 * A backend that cannot reach a system clipboard does nothing: the runtime
 * keeps the program's text itself (docs/adr/1709-*.md). */
void qbrt_plat_clipboard_set_text(const char *text);
/* _CLIPBOARD$: the text on the system clipboard, NUL-terminated, for the caller
 * to free(); empty when it holds no text, NULL when it cannot be reached. */
char *qbrt_plat_clipboard_text(void);

/* $RESIZE and the _RESIZE statement: whether the user may resize the window,
 * and how the screen is shown in it. With ON the screen keeps its pixels, with
 * STRETCH it is stretched to fill the window, with SMOOTH stretched and
 * filtered; with OFF, the state at the start, the window keeps the screen's
 * size. Called at startup for $RESIZE (never with OFF, the default) and at any
 * time for the statement. The screen's size does not change. What a program
 * reads of it is the runtime's (gfx/qbrt_window.c, docs/adr/1701-*.md), so a
 * backend that cannot do one of these may ignore it. */
#define QBRT_RESIZE_OFF 0
#define QBRT_RESIZE_ON 1
#define QBRT_RESIZE_STRETCH 2
#define QBRT_RESIZE_SMOOTH 3
void qbrt_plat_window_resize(int mode);

/* Make the window w by h pixels, each 1 to 32767: the size that the program's
 * SCREEN, the return to the screen's size or the shape kept by STRETCH and
 * SMOOTH asks for (gfx/qbrt_window.c). A window not yet open opens at the last
 * size given, 640 by 400 before the first. Never called while full screen is in
 * effect. If the window gets another size all the same, the backend reports that
 * one with QBRT_EV_RESIZE, and when the system goes on insisting on one, with value 1.
 * A backend with no window of its own does nothing. */
void qbrt_plat_window_size(int w, int h);
/* How many times the size of a w by h screen a $RESIZE:STRETCH or SMOOTH window
 * is given (docs/adr/1054-*.md), 1 for a screen that is too large for more; 0 to
 * follow qb64pe's rules throughout, as a backend with no window of its own does. */
int qbrt_plat_window_enlarge(int w, int h);

/* _FULLSCREEN: ask for mode 0 (a window), 1 (stretched) or 2 (square
 * pixels), smooth 1 for filtered scaling. The backend applies it when it
 * can; until then the runtime reports the request. */
void qbrt_plat_fullscreen_request(int mode, int smooth);
/* The full-screen mode in effect: 0, 1 or 2. */
int qbrt_plat_fullscreen_mode(void);

/* _DESKTOPWIDTH, _DESKTOPHEIGHT: the display's size in pixels; 0 and 0 when
 * the backend has no display to ask (headless, a program without a window). */
void qbrt_plat_desktop_size(int32_t *w, int32_t *h);

/* --- 1c. dialogs (docs/adr/1710-*.md) -------------------------------------
 *
 * One dialog at a time. The strings are the program's bytes, NUL-terminated and
 * never NULL; "" where the program gave none. They are data: a backend that
 * runs a tool for a dialog passes each as an argument of its own, never through
 * a shell and never where the tool looks for its options. (Qt looks for its own
 * in all of kdialog's arguments: dialogs.c, kdialog_args.) */
enum {
    QBRT_DIALOG_MESSAGE = 1, /* title, text, icon, buttons, button */
    QBRT_DIALOG_INPUT,       /* title, text, initial, password */
    QBRT_DIALOG_OPEN,        /* title, initial (a path), patterns, filter_name, multiple */
    QBRT_DIALOG_SAVE,        /* title, initial (a path), patterns, filter_name */
    QBRT_DIALOG_FOLDER,      /* title, initial (a path) */
    QBRT_DIALOG_COLOUR,      /* title, colour */
    QBRT_DIALOG_NOTIFY       /* title, text, icon: a notification, no answer */
};
enum { QBRT_ICON_INFO, QBRT_ICON_WARNING, QBRT_ICON_ERROR, QBRT_ICON_QUESTION };
enum { QBRT_BUTTONS_OK, QBRT_BUTTONS_OKCANCEL, QBRT_BUTTONS_YESNO, QBRT_BUTTONS_YESNOCANCEL };

typedef struct qbrt_dialog {
    int kind; /* QBRT_DIALOG_* */
    const char *title, *text, *initial;
    int password;                /* the text typed is not shown */
    const char *const *patterns; /* "*.bas"; for OPEN and SAVE, n_patterns of them */
    int n_patterns;
    const char *filter_name;     /* what the patterns are called */
    int multiple;                /* several files may be chosen */
    int icon, buttons;           /* QBRT_ICON_*, QBRT_BUTTONS_* */
    int button;                  /* the default button, numbered as in the answer */
    uint32_t colour;             /* 0xRRGGBB, chosen at first */
} qbrt_dialog;

/* A cancelled dialog leaves all three 0. */
typedef struct qbrt_dialog_answer {
    int button;      /* MESSAGE: 1 OK or Yes, 2 the No of three buttons, else 0 */
    uint32_t colour; /* COLOUR: 0xFFRRGGBB */
    char *text;      /* the others: malloc'd, the caller frees it; several files are separated by | */
} qbrt_dialog_answer;

/* Show a dialog: 0 when none can be shown, which the program sees as
 * cancelled. A backend whose dialogs block returns 1 once it is answered. */
int qbrt_plat_dialog_start(const qbrt_dialog *d);
/* 1 when the dialog has ended, with its answer in *a; 0 while it is open.
 * Never blocks. The runtime calls it until it gives 1 or the program ends;
 * qbrt_plat_shutdown closes a dialog that is still open. */
int qbrt_plat_dialog_poll(qbrt_dialog_answer *a);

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

/* The voices of SOUND and PLAY (docs/adr/1622-*.md). 1: the device plays as the
 * program runs and takes them with qbrt_plat_push_voices. 0: nothing plays
 * (QBRT_AUDIO_DRAIN=never), and the runtime pushes the voices' sum with
 * qbrt_plat_push_audio. */
int qbrt_plat_audio_live(void);

/* Queue the frames of voices 0 to 3, at the device's rate; 0 frames for a
 * voice that has none. A voice plays after its own earlier frames, and
 * together with the other voices and the raw samples, whatever the program
 * does meanwhile; voices with nothing left to play start together, now. */
#define QBRT_AUDIO_VOICES 4
typedef struct {
    const float *samples; /* interleaved stereo in [-1, 1] */
    size_t frames;
} qbrt_plat_voice;
void qbrt_plat_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate);

/* BEEP: the host's alert sound, outside the audio queue (qb64pe: the operating
 * system's beep, which does not touch the audio engine). */
void qbrt_plat_beep(void);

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
 *   pointer's window pixel. A wheel step is a press and a release.
 * QBRT_EV_RESIZE: the window's user gave it the size x by y, in window
 *   pixels, each 1 to 32767; also while the mode is QBRT_RESIZE_OFF, if the backend lets that
 *   happen (docs/adr/1701-*.md). value 1: the system refused the size that the runtime
 *   set instead of this one, so the runtime leaves it alone; otherwise the two would
 *   answer each other for ever. The same size again with value 0: the runtime may set
 *   its own once more. Also the display's size when full screen begins. A backend whose
 *   own clock reads the window's events hands one on at once with qbrt_window_resized,
 *   for a program that reads no input. */
typedef struct qbrt_input_event {
    int type;    /* QBRT_EV_* */
    int code;
    int value;
    int mods;
    int x, y;
} qbrt_input_event;

enum { QBRT_EV_NONE = 0, QBRT_EV_KEY, QBRT_EV_FOCUS, QBRT_EV_MOUSE_MOVE, QBRT_EV_MOUSE_BUTTON, QBRT_EV_RESIZE };
enum { QBRT_MOD_SHIFT = 1, QBRT_MOD_CTRL = 2, QBRT_MOD_ALT = 4, QBRT_MOD_CAPS = 8, QBRT_MOD_NUM = 16 };

/* Fetch the next pending input event; returns 0 when there is none. The
 * runtime drains it whenever the program reads input. The headless backend
 * has no input unless QBRT_INPUT names an input script (docs/adr/1055-*.md). */
int qbrt_plat_poll_input(qbrt_input_event *ev);

/* 1 when a key press can still arrive through qbrt_plat_poll_input, 0 when
 * none ever will: a window or a frontend (the sdl2 backend with a window, the
 * browser, a libretro core) always can; the headless backend only while its
 * input script (QBRT_INPUT) has steps left. END in a program without $CONSOLE
 * (docs/adr/1628-*.md) and INPUT on the screen and INPUT$ (docs/adr/1599-*.md) wait for
 * a key only while this is 1. */
int qbrt_plat_key_can_arrive(void);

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
    QBRT_PE_NOT_EMPTY = -5, /* qbrt_plat_rmdir only */
    QBRT_PE_INVALID = -6    /* qbrt_plat_rename only */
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

/* Turn the separators of a file or directory name into the host's, in place,
 * as libqb's filepath_fix_directory does (docs/adr/1573-backslash-path-separator.md):
 * '\\' becomes '/' on every host but Windows, where the path is left as it
 * is. Called on every name a program gives to a file statement or function,
 * before the name reaches any other call below. */
void qbrt_plat_path_fix(char *path);

/* 0 nothing there, 1 a regular file, 2 a directory, 3 something else. */
int qbrt_plat_path_kind(const char *path);
/* Delete a file: 0 or a QBRT_PE_* error. */
int qbrt_plat_remove(const char *path);
/* Rename a file or directory as POSIX rename() does: 0, QBRT_PE_NOT_FOUND
 * (ENOENT), QBRT_PE_INVALID (EINVAL), QBRT_PE_ACCESS (EACCES) or QBRT_PE_OTHER. */
int qbrt_plat_rename(const char *from, const char *to);
/* Create a directory: 0 or a QBRT_PE_* error (QBRT_PE_EXISTS if it exists). */
int qbrt_plat_mkdir(const char *path);
/* Remove an empty directory: 0, QBRT_PE_NOT_EMPTY if it has entries, or another QBRT_PE_* error. */
int qbrt_plat_rmdir(const char *path);
/* Directory listing: open returns NULL if dir cannot be read; next returns
 * the next entry name (no "." or ".."), or NULL at the end. */
void *qbrt_plat_dir_open(const char *dir);
const char *qbrt_plat_dir_next(void *dir);
void qbrt_plat_dir_close(void *dir);
/* The absolute, symlink-free form of path as realpath() gives it (on Windows
 * the full path with '/' separators), into buf; 0, or -1 when it cannot be
 * made (nothing there, or no such call on the target). */
int qbrt_plat_realpath(const char *path, char *buf, size_t cap);
/* Free bytes on the volume that holds dir, 0 when that cannot be told. */
uint64_t qbrt_plat_free_space(const char *dir);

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
/* Run cmd through the host's shell, as system() does, after the console text
 * written so far has gone out. Returns system()'s wait status and puts the
 * command's exit status in *exit_status (when not NULL); -1 when no shell
 * could be started, as on a target that has none (docs/adr/1343-*.md). */
int qbrt_plat_shell(const char *cmd, int *exit_status);
/* 1 while the command qbrt_plat_shell started still runs, for a host that cannot
 * hold the program until its end (a browser page, docs/adr/1711-*.md): the runtime
 * then waits and asks again. 0 when it has ended, with qbrt_plat_shell's two results,
 * or when that call had given them already. */
int qbrt_plat_shell_pending(int *raw, int *exit_status);
/* Start cmd through the host's shell and return at once, without waiting for it
 * or reaping it (SHELL _DONTWAIT); 0 when it was started, -1 when it could not be,
 * as on a target that has no shell (docs/adr/1343-*.md). */
int qbrt_plat_shell_nowait(const char *cmd);
/* The process id of the program, as getpid() gives it (GetCurrentProcessId on
 * Windows). A target with no processes gives 1 (docs/adr/1592-*.md). */
int qbrt_plat_getpid(void);

/* --- 9. host-driven execution (docs/adr/1062-*.md) ------------------------
 *
 * The host entry: implemented by the runtime, called by a host that owns
 * the main loop. Exactly one of the host and the program runs at a time:
 * qbrt_host_step() runs the program until its next yield and returns there.
 * Between steps the host calls no other qbrt_* function.
 *
 * Every platform call above is made by the program, on its own context,
 * including qbrt_plat_init() (at the first step) and qbrt_plat_shutdown().
 * A backend whose work must run on the host's thread (the sdl2 backend's
 * window, events, audio device and controllers) hands it over with a host
 * call (qbrt_plat_ctx_call), which the host's step runs at once and which
 * the host does not see (docs/adr/1222-*.md).
 *
 * Step results:
 *   QBRT_STEP_FRAME     _DISPLAY has presented a frame.
 *   QBRT_STEP_WAIT      the program waits (_DELAY, _LIMIT, SLEEP, the END
 *                       prompt). wait_ns is how long, from the yield; or
 *                       QBRT_WAIT_INPUT: until a line of console input. When
 *                       it is next stepped, the program completes the wait
 *                       through qbrt_plat_sleep_ns(wait_ns), so a host may
 *                       wait before stepping again or step at once. An
 *                       input wait never blocks: when stepped, the program
 *                       reads the line if qbrt_plat_console_line_ready(0)
 *                       says one is there, else it yields the same wait
 *                       again.
 *   QBRT_STEP_POLL      the program read input, TIMER or the audio queue
 *                       and the poll budget had passed since its last yield.
 *   QBRT_STEP_FINISHED  END, SYSTEM, an unhandled error or the end of the
 *                       program: exit_code is the process status the
 *                       straight-through program would exit with. The
 *                       program's context is never resumed. */
enum { QBRT_STEP_FRAME = 1, QBRT_STEP_WAIT, QBRT_STEP_POLL, QBRT_STEP_FINISHED };
#define QBRT_WAIT_INPUT UINT64_MAX

typedef struct qbrt_host_step_info {
    int kind;         /* QBRT_STEP_* */
    uint64_t wait_ns; /* QBRT_STEP_WAIT */
    int exit_code;    /* QBRT_STEP_FINISHED */
} qbrt_host_step_info;

/* Create the program's context (argc/argv as the process's own); the
 * program does not run until the first step. 0, or -1 if the context
 * cannot be created. Once per process. */
int qbrt_host_start(int argc, char **argv);
/* The poll budget: a poll point yields only when this much time has passed
 * since the program's last yield. Default one host frame (1/60 s); 0 yields
 * at every poll point. */
void qbrt_host_set_poll_budget(uint64_t ns);
/* Run the program until its next yield or its end. */
void qbrt_host_step(qbrt_host_step_info *info);
/* End the program if it has not finished (at its current yield, as SYSTEM
 * would: audio finished, qbrt_plat_shutdown(), status 0), release its
 * context and return its exit status. */
int qbrt_host_stop(void);

/* The mechanism: implemented per host, used only by the runtime's side of
 * the host entry. The desktop backends use a program thread
 * (runtime/backends/thread/qbrt_thread.c, POSIX threads); make TARGET=wasm
 * uses JSPI or Asyncify (runtime/backends/emscripten/, docs/adr/1064-*.md). */

/* Create the program's context with a stack of stack_bytes; entry runs at
 * the first resume. 0, or on failure a negative value: minus the error number
 * the host reported (the pthread error code), else -1. */
int qbrt_plat_ctx_start(void (*entry)(void), size_t stack_bytes);
/* Host side: run the program until it yields or ends; 1 when it has ended
 * (entry returned or qbrt_plat_ctx_exit was called), else 0. */
int qbrt_plat_ctx_resume(void);
/* Program side: hand control to the host and wait for the next resume. */
void qbrt_plat_ctx_yield(void);
/* Program side: run fn(arg) on the host's context, inside the host's
 * qbrt_plat_ctx_resume, and return once it has run; the program does not
 * yield. Anywhere but on the program's context fn runs at once. */
void qbrt_plat_ctx_call(void (*fn)(void *), void *arg);
/* Program side: end the program now, from any depth; does not return. */
void qbrt_plat_ctx_exit(void);
/* Host side, after the program has ended: release its context. */
void qbrt_plat_ctx_join(void);

#endif
