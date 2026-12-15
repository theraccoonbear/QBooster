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

/* Read up to cap-1 bytes of one input line into buf (NUL-terminated).
 * Returns the number of bytes read, or -1 at end of input. */
long qbrt_plat_console_read_line(char *buf, size_t cap);

/* --- 1. video ------------------------------------------------------------ */

/* Show one finished frame: w*h pixels, 32-bit BGRA (byte order B,G,R,A in
 * memory, i.e. 0xAARRGGBB as a little-endian uint32_t), rows top to bottom,
 * pitch = w*4 bytes. The buffer belongs to the caller and is only read
 * during the call. */
void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h);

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

typedef struct qbrt_input_event {
    int type;    /* QBRT_EV_* */
    int code;    /* key code / button / axis, backend-normalised */
    int value;   /* press state, axis value, or character */
} qbrt_input_event;

enum { QBRT_EV_NONE = 0, QBRT_EV_KEY, QBRT_EV_CHAR, QBRT_EV_MOUSE, QBRT_EV_PAD, QBRT_EV_QUIT };

/* Fetch the next pending input event; returns 0 when there is none. */
int qbrt_plat_poll_input(qbrt_input_event *ev);

/* --- 4. storage (settings files and similar small files) ---------------- */

/* Read a whole named file into a malloc'd buffer; returns NULL if absent.
 * Names are relative to a per-program storage area the backend chooses. */
void *qbrt_plat_storage_read(const char *name, size_t *len);

/* Replace a named file with len bytes; returns 0 on success. */
int qbrt_plat_storage_write(const char *name, const void *data, size_t len);

/* --- 5. http (optional; backends may return -1 for "not available") ----- */

/* Start a request; returns a handle >= 0, or -1 if unsupported. */
int qbrt_plat_http_start(const char *method, const char *url,
                         const char *headers, const void *body, size_t body_len);

/* Poll a request: 0 = still running, 1 = done (status/body set), -1 = failed.
 * *body is malloc'd and owned by the caller once returned. */
int qbrt_plat_http_poll(int handle, int *status, void **body, size_t *body_len);

/* --- 6. time ------------------------------------------------------------- */

/* Monotonic time in nanoseconds since an arbitrary origin. */
uint64_t qbrt_plat_time_ns(void);

/* Wall-clock local time, broken down (for TIME$/DATE$). */
void qbrt_plat_local_time(int *year, int *month, int *day,
                          int *hour, int *minute, int *second);

#endif
