/*
 * headless backend: console programs and tests without a display.
 *
 * Milestone 1 implements console text, time and storage; frames and audio
 * are accepted and dropped. Writing frames to PNG and audio to a file is
 * milestone 3 work.
 */
#define _XOPEN_SOURCE 700
#include "../../platform.h"

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>

static int prog_argc;
static char **prog_argv;
static char exe_path[PATH_MAX];

void qbrt_plat_init(int argc, char **argv) {
    prog_argc = argc;
    prog_argv = argv;
    ssize_t n = readlink("/proc/self/exe", exe_path, sizeof exe_path - 1);
    if (n > 0) {
        exe_path[n] = 0;
    } else if (argc > 0 && !realpath(argv[0], exe_path)) {
        snprintf(exe_path, sizeof exe_path, "%s", argv[0]);
    }
}

void qbrt_plat_shutdown(void) {
    fflush(stdout);
}

void qbrt_plat_console_write(const char *data, size_t len) {
    fwrite(data, 1, len, stdout);
}

void qbrt_plat_error_write(const char *data, size_t len) {
    fwrite(data, 1, len, stderr);
    fflush(stderr);
}

long qbrt_plat_console_read_line(char *buf, size_t cap) {
    fflush(stdout);
    if (cap == 0 || !fgets(buf, (int)cap, stdin))
        return -1;
    return (long)strlen(buf);
}

void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    (void)bgra;
    (void)w;
    (void)h;
}

/* Audio: a 48000 Hz device that discards its samples. By default it never
 * plays anything, so the queue only grows; with QBRT_AUDIO_DRAIN=realtime
 * it plays at the device rate against the monotonic clock, as qb64pe's
 * console build does (docs/adr/0005-headless-audio-queue.md). */
#define AUDIO_RATE 48000

static uint64_t audio_queued;  /* frames pushed and not yet played */
static uint64_t audio_t0;      /* ns: when the frame at the head started playing */
static int audio_realtime = -1;

static void audio_drain(void) {
    if (audio_realtime < 0) {
        const char *v = getenv("QBRT_AUDIO_DRAIN");
        audio_realtime = v && strcmp(v, "realtime") == 0;
    }
    if (!audio_realtime)
        return;
    uint64_t now = qbrt_plat_time_ns();
    uint64_t played = (now - audio_t0) * AUDIO_RATE / 1000000000u;
    if (played >= audio_queued) {
        audio_queued = 0;
        audio_t0 = now;
    } else {
        audio_queued -= played;
        audio_t0 += played * 1000000000u / AUDIO_RATE;
    }
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    (void)samples;
    (void)rate;
    audio_drain();
    audio_queued += frames;
    return frames;
}

int qbrt_plat_audio_rate(void) {
    return AUDIO_RATE;
}

size_t qbrt_plat_audio_queued(void) {
    audio_drain();
    return (size_t)audio_queued;
}

int qbrt_plat_poll_input(qbrt_input_event *ev) {
    (void)ev;
    return 0;
}

int qbrt_plat_key_down(int32_t code) {
    (void)code;
    return 0;
}

int32_t qbrt_plat_key_hit(void) {
    return 0;
}

int qbrt_plat_joystick_count(void) {
    return 0;
}

void *qbrt_plat_storage_read(const char *name, size_t *len) {
    FILE *f = fopen(name, "rb");
    if (!f)
        return NULL;
    char *buf = NULL;
    size_t n = 0, cap = 0;
    for (;;) {
        if (n == cap) {
            cap = cap ? cap * 2 : 4096;
            char *nb = realloc(buf, cap);
            if (!nb) {
                free(buf);
                fclose(f);
                return NULL;
            }
            buf = nb;
        }
        size_t r = fread(buf + n, 1, cap - n, f);
        n += r;
        if (r == 0)
            break;
    }
    fclose(f);
    *len = n;
    return buf;
}

int qbrt_plat_storage_write(const char *name, const void *data, size_t len) {
    FILE *f = fopen(name, "wb");
    if (!f)
        return -1;
    size_t w = fwrite(data, 1, len, f);
    return (fclose(f) == 0 && w == len) ? 0 : -1;
}

int qbrt_plat_http_start(const char *method, const char *url,
                         const char *headers, const void *body, size_t body_len) {
    (void)method;
    (void)url;
    (void)headers;
    (void)body;
    (void)body_len;
    return -1;
}

int qbrt_plat_http_poll(int handle, int *status, void **body, size_t *body_len) {
    (void)handle;
    (void)status;
    (void)body;
    (void)body_len;
    return -1;
}

uint64_t qbrt_plat_time_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000u + (uint64_t)ts.tv_nsec;
}

void qbrt_plat_sleep_ns(uint64_t ns) {
    uint64_t end = qbrt_plat_time_ns() + ns;
    for (uint64_t now = qbrt_plat_time_ns(); now < end; now = qbrt_plat_time_ns()) {
        uint64_t left = end - now;
        struct timespec ts;
        ts.tv_sec = (time_t)(left / 1000000000u);
        ts.tv_nsec = (long)(left % 1000000000u);
        nanosleep(&ts, NULL);
    }
}

void qbrt_plat_local_time(int *year, int *month, int *day,
                          int *hour, int *minute, int *second) {
    time_t t = time(NULL);
    struct tm tmv;
    localtime_r(&t, &tmv);
    *year = tmv.tm_year + 1900;
    *month = tmv.tm_mon + 1;
    *day = tmv.tm_mday;
    *hour = tmv.tm_hour;
    *minute = tmv.tm_min;
    *second = tmv.tm_sec;
}

uint32_t qbrt_plat_millis_since_midnight(void) {
    struct timespec ts;
    struct tm tmv;
    clock_gettime(CLOCK_REALTIME, &ts);
    time_t t = ts.tv_sec;
    localtime_r(&t, &tmv);
    return (uint32_t)((tmv.tm_hour * 3600 + tmv.tm_min * 60 + tmv.tm_sec) * 1000 + ts.tv_nsec / 1000000);
}

/* ---- files ---------------------------------------------------------------- */

#define MAX_FILES 256
static FILE *files[MAX_FILES];

static int pe_from_errno(int e) {
    switch (e) {
    case ENOENT:
    case ENOTDIR: return QBRT_PE_NOT_FOUND;
    case EEXIST: return QBRT_PE_EXISTS;
    case EACCES:
    case EPERM:
    case EISDIR:
    case EROFS: return QBRT_PE_ACCESS;
    default: return QBRT_PE_OTHER;
    }
}

int qbrt_plat_file_open(const char *path, int flags) {
    int h;
    for (h = 0; h < MAX_FILES && files[h]; h++)
        ;
    if (h == MAX_FILES)
        return QBRT_PE_OTHER;
    const char *mode;
    if (flags & QBRT_FILE_APPEND)
        mode = (flags & QBRT_FILE_READ) ? "a+b" : "ab";
    else if ((flags & QBRT_FILE_READ) && (flags & QBRT_FILE_WRITE))
        mode = (flags & QBRT_FILE_TRUNCATE) ? "w+b" : "r+b";
    else if (flags & QBRT_FILE_WRITE)
        mode = (flags & QBRT_FILE_TRUNCATE) ? "wb" : "r+b";
    else
        mode = "rb";
    FILE *f = fopen(path, mode);
    if (!f && errno == ENOENT && (flags & QBRT_FILE_CREATE) && !strcmp(mode, "r+b")) {
        FILE *c = fopen(path, "wb");
        if (c) {
            fclose(c);
            f = fopen(path, mode);
        }
    }
    if (!f)
        return pe_from_errno(errno);
    struct stat st;
    if (fstat(fileno(f), &st) == 0 && S_ISDIR(st.st_mode)) {
        fclose(f);
        return QBRT_PE_ACCESS;
    }
    files[h] = f;
    return h;
}

void qbrt_plat_file_close(int h) {
    if (h >= 0 && h < MAX_FILES && files[h]) {
        fclose(files[h]);
        files[h] = NULL;
    }
}

long qbrt_plat_file_read(int h, int64_t pos, void *buf, size_t len) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    FILE *f = files[h];
    if (pos >= 0 && fseeko(f, (off_t)pos, SEEK_SET) != 0)
        return pe_from_errno(errno);
    size_t n = fread(buf, 1, len, f);
    if (n < len && ferror(f)) {
        clearerr(f);
        return QBRT_PE_OTHER;
    }
    clearerr(f);
    return (long)n;
}

int qbrt_plat_file_write(int h, int64_t pos, const void *buf, size_t len) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    FILE *f = files[h];
    if (pos >= 0 && fseeko(f, (off_t)pos, SEEK_SET) != 0)
        return pe_from_errno(errno);
    if (len && fwrite(buf, 1, len, f) != len) {
        clearerr(f);
        return QBRT_PE_OTHER;
    }
    fflush(f);
    return 0;
}

int64_t qbrt_plat_file_size(int h) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    struct stat st;
    fflush(files[h]);
    if (fstat(fileno(files[h]), &st) != 0)
        return pe_from_errno(errno);
    return S_ISREG(st.st_mode) ? (int64_t)st.st_size : 0;
}

int qbrt_plat_path_kind(const char *path) {
    struct stat st;
    if (stat(path, &st) != 0)
        return 0;
    if (S_ISREG(st.st_mode))
        return 1;
    if (S_ISDIR(st.st_mode))
        return 2;
    return 3;
}

int qbrt_plat_remove(const char *path) {
    return remove(path) == 0 ? 0 : pe_from_errno(errno);
}

int qbrt_plat_mkdir(const char *path) {
    return mkdir(path, S_IRWXU | S_IRWXG) == 0 ? 0 : pe_from_errno(errno);
}

int qbrt_plat_rmdir(const char *path) {
    if (rmdir(path) == 0)
        return 0;
    return errno == ENOTEMPTY ? QBRT_PE_NOT_EMPTY : pe_from_errno(errno);
}

void *qbrt_plat_dir_open(const char *dir) {
    return opendir(dir);
}

const char *qbrt_plat_dir_next(void *dir) {
    struct dirent *e;
    while ((e = readdir((DIR *)dir)) != NULL)
        if (strcmp(e->d_name, ".") && strcmp(e->d_name, ".."))
            return e->d_name;
    return NULL;
}

void qbrt_plat_dir_close(void *dir) {
    if (dir)
        closedir((DIR *)dir);
}

/* ---- process environment ---------------------------------------------------- */

int qbrt_plat_argc(void) {
    return prog_argc;
}

const char *qbrt_plat_argv(int i) {
    if (i == 0)
        return exe_path;
    return i > 0 && i < prog_argc ? prog_argv[i] : NULL;
}

const char *qbrt_plat_getenv(const char *name) {
    return getenv(name);
}

int qbrt_plat_setenv(const char *name, const char *value) {
    if (!value)
        return unsetenv(name);
    return setenv(name, value, 1);
}

int qbrt_plat_getcwd(char *buf, size_t cap) {
    return getcwd(buf, cap) ? 0 : -1;
}

int qbrt_plat_chdir(const char *path) {
    return chdir(path);
}
