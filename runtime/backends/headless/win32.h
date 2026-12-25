/*
 * The POSIX calls of the headless and libretro backends, on Windows with
 * MinGW-w64 (docs/adr/1344-*.md). Included after the C library's headers;
 * each call keeps its POSIX name through a macro, so the backends read the
 * same on every host. Only what MinGW-w64's C runtime does not already
 * provide (unistd.h's read, getcwd, chdir and rmdir, dirent.h) is here.
 */
#ifndef QBRT_HEADLESS_WIN32_H
#define QBRT_HEADLESS_WIN32_H

#include <direct.h>
#include <errno.h>
#include <fcntl.h>
#include <io.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <windows.h>

#ifndef CREATE_WAITABLE_TIMER_HIGH_RESOLUTION
#define CREATE_WAITABLE_TIMER_HIGH_RESOLUTION 0x00000002
#endif
#ifndef CLOCK_REALTIME
#define CLOCK_REALTIME 0
#endif
#ifndef CLOCK_MONOTONIC
#define CLOCK_MONOTONIC 1
#endif

/* CLOCK_MONOTONIC from the performance counter, CLOCK_REALTIME from the
 * system time (100 ns steps since 1601). */
static inline int qbrt_w32_clock_gettime(int clock, struct timespec *ts) {
    if (clock == CLOCK_MONOTONIC) {
        LARGE_INTEGER f, c;
        QueryPerformanceFrequency(&f);
        QueryPerformanceCounter(&c);
        ts->tv_sec = (time_t)(c.QuadPart / f.QuadPart);
        ts->tv_nsec = (long)((c.QuadPart % f.QuadPart) * 1000000000 / f.QuadPart);
    } else {
        FILETIME ft;
        uint64_t t;
        GetSystemTimePreciseAsFileTime(&ft);
        t = ((uint64_t)ft.dwHighDateTime << 32 | ft.dwLowDateTime) - UINT64_C(116444736000000000);
        ts->tv_sec = (time_t)(t / 10000000u);
        ts->tv_nsec = (long)(t % 10000000u * 100u);
    }
    return 0;
}
#undef clock_gettime
#define clock_gettime qbrt_w32_clock_gettime

/* A high-resolution waitable timer: Sleep() rounds up to the system tick
 * (15.6 ms unless a process raised the timer resolution). */
static inline void qbrt_w32_nanosleep(const struct timespec *ts) {
    static HANDLE timer;
    LARGE_INTEGER due;
    int64_t ns = (int64_t)ts->tv_sec * 1000000000 + ts->tv_nsec;
    if (!timer)
        timer = CreateWaitableTimerExW(NULL, NULL, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
    if (!timer)
        timer = CreateWaitableTimerExW(NULL, NULL, 0, TIMER_ALL_ACCESS);
    due.QuadPart = -(ns + 99) / 100;
    if (timer && SetWaitableTimer(timer, &due, 0, NULL, NULL, FALSE))
        WaitForSingleObject(timer, INFINITE);
    else
        Sleep((DWORD)((ns + 999999) / 1000000));
}
#undef nanosleep
#define nanosleep(ts, rem) qbrt_w32_nanosleep(ts)

#undef localtime_r
#define localtime_r(t, tm) (localtime_s((tm), (t)) ? NULL : (tm))

#undef mkdir
#define mkdir(path, mode) _mkdir(path)

#undef realpath
#define realpath(path, buf) _fullpath((buf), (path), PATH_MAX)

static inline int qbrt_w32_setenv(const char *name, const char *value) {
    return _putenv_s(name, value) ? -1 : 0;
}
#define setenv(name, value, overwrite) qbrt_w32_setenv((name), (value))
#define unsetenv(name) qbrt_w32_setenv((name), "")

#define fseeko(f, pos, whence) _fseeki64((f), (pos), (whence))
#define off_t int64_t

/* The program's console streams carry bytes as on Linux: no CR is added to a
 * line feed written, nor taken from a CR LF read (docs/adr/1344-*.md). */
static inline void qbrt_w32_binary_stdio(void) {
    _setmode(0, _O_BINARY);
    _setmode(1, _O_BINARY);
    _setmode(2, _O_BINARY);
}

/* fopen, with /dev/stdin, /dev/stdout and /dev/stderr naming the standard
 * streams as on Linux, the reference (programs write results there:
 * conformance/win_noconsole.bas, SSS's --version). The stream is a duplicate
 * of the descriptor, so closing the file leaves the program's own open. */
static inline FILE *qbrt_w32_fopen(const char *path, const char *mode) {
    static const char *const dev[] = {"/dev/stdin", "/dev/stdout", "/dev/stderr"};
    for (int fd = 0; fd < 3; fd++) {
        if (strcmp(path, dev[fd]) == 0) {
            int d;
            FILE *f;
            fflush(fd == 2 ? stderr : stdout);
            d = _dup(fd);
            if (d < 0)
                return NULL;
            _setmode(d, _O_BINARY);
            f = _fdopen(d, mode[0] == 'r' && mode[1] != '+' && mode[2] != '+' ? "rb" : "ab");
            if (!f)
                _close(d);
            return f;
        }
    }
    return fopen(path, mode);
}

/* Paths the backend reports (the executable's, the current directory) use
 * '/', which Windows accepts too and which the runtime splits paths on. */
static inline char *qbrt_w32_slashes(char *path) {
    for (char *p = path; *p; p++)
        if (*p == '\\')
            *p = '/';
    return path;
}

/* The executable's full path (COMMAND$(0); its directory becomes current). */
static inline long qbrt_w32_exe_path(char *buf, size_t cap) {
    DWORD n = GetModuleFileNameA(NULL, buf, (DWORD)cap);
    if (n == 0 || n >= cap)
        return -1;
    buf[n] = 0;
    qbrt_w32_slashes(buf);
    return (long)n;
}

/* rename() as POSIX has it (conformance case name_stmt): replaces an existing
 * file, does nothing when both names are the same file, and gives EINVAL for a
 * directory moved into itself; the C library's rename() refuses an existing
 * target. Other failures: EEXIST when a target is in the way, ENOENT for a
 * missing name or directory, EACCES when access is denied, else EIO. */
static inline int qbrt_w32_rename(const char *from, const char *to) {
    char f[PATH_MAX], t[PATH_MAX];
    if (!*from || !*to || !_fullpath(f, from, sizeof f) || !_fullpath(t, to, sizeof t)) {
        errno = ENOENT;
        return -1;
    }
    DWORD attr = GetFileAttributesA(f);
    if (attr == INVALID_FILE_ATTRIBUTES) {
        errno = ENOENT;
        return -1;
    }
    qbrt_w32_slashes(f);
    qbrt_w32_slashes(t);
    size_t n = strlen(f);
    if (!_stricmp(f, t))
        return 0;
    if ((attr & FILE_ATTRIBUTE_DIRECTORY) && !_strnicmp(f, t, n) && t[n] == '/') {
        errno = EINVAL;
        return -1;
    }
    if (attr & FILE_ATTRIBUTE_DIRECTORY) {
        /* POSIX replaces an empty directory; RemoveDirectory refuses a
         * non-empty one, which then fails below as before (name_dir_onto_empty) */
        DWORD ta = GetFileAttributesA(to);
        if (ta != INVALID_FILE_ATTRIBUTES && (ta & FILE_ATTRIBUTE_DIRECTORY))
            RemoveDirectoryA(to);
    }
    if (MoveFileExA(from, to, (attr & FILE_ATTRIBUTE_DIRECTORY) ? 0 : MOVEFILE_REPLACE_EXISTING))
        return 0;
    DWORD e = GetLastError();
    if (GetFileAttributesA(to) != INVALID_FILE_ATTRIBUTES)
        errno = EEXIST; /* POSIX: ENOTEMPTY, EISDIR or ENOTDIR, a target in the way */
    else
        errno = e == ERROR_FILE_NOT_FOUND || e == ERROR_PATH_NOT_FOUND ? ENOENT
                : e == ERROR_ACCESS_DENIED                          ? EACCES
                                                                    : EIO;
    return -1;
}
#define rename(from, to) qbrt_w32_rename((from), (to))

/* >0 when standard input has data (or its end) within wait_ns, 0 when not,
 * <0 on an error. A pipe is polled for data; a file, the null device and a
 * closed pipe are always ready (the read then returns the data or the end);
 * a console handle is signalled by any console event. */
static inline int qbrt_w32_in_wait(uint64_t wait_ns) {
    HANDLE h = GetStdHandle(STD_INPUT_HANDLE);
    uint64_t end_ms = GetTickCount64() + (wait_ns + 999999) / 1000000;
    DWORD mode;
    if (h == INVALID_HANDLE_VALUE || h == NULL)
        return 1;
    if (GetFileType(h) == FILE_TYPE_PIPE) {
        for (;;) {
            DWORD avail = 0;
            if (!PeekNamedPipe(h, NULL, 0, NULL, &avail, NULL) || avail > 0)
                return 1;
            if (GetTickCount64() >= end_ms)
                return 0;
            Sleep(1);
        }
    }
    if (GetConsoleMode(h, &mode)) {
        uint64_t ms = (wait_ns + 999999) / 1000000;
        DWORD r = WaitForSingleObject(h, ms > 0xFFFFFFF0u ? INFINITE : (DWORD)ms);
        return r == WAIT_OBJECT_0 ? 1 : r == WAIT_TIMEOUT ? 0 : -1;
    }
    return 1;
}

#endif
