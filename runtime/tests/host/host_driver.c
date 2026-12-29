/* A host for the handshake tests of host-driven execution (platform.h
 * section 9, docs/adr/1062-*.md), run by scripts/host-test.sh. It is linked
 * with a program qbooster translated from runtime/tests/host/NAME.bas and
 * replaces the runtime's main(): it steps the program and writes one line
 * per step to stdout, the stream the program's PRINT writes to, so the
 * output shows the order in which program and host ran.
 *
 * usage: host_driver [--budget NS] [--stop-after N] [--pipe [--feed N TEXT]... [--close N]]
 *                    [--expect-window]
 *   --budget NS     the poll budget (default: the runtime's, one host frame)
 *   --stop-after N  call qbrt_host_stop() after N steps that did not finish
 *   --pipe          the program's stdin is a pipe the driver writes into
 *   --feed N TEXT   write TEXT (\n stands for a newline) into the pipe once N
 *                   input waits have been reported (0: before the first step)
 *   --close N       close the pipe's write end once N input waits have been
 *                   reported (0: before the first step)
 *   --expect-window with the sdl2 backend, the program shows a window
 *
 * Checks of its own, reported as "FAIL ..." lines and exit status 99: each
 * step reports a known kind, a wait's wait_ns, a step after the end reports
 * the end again, and qbrt_host_stop() returns the status the end reported.
 *
 * Built with QBRT_HOST_TEST_SDL2 (scripts/host-test.sh --sdl2), against the
 * sdl2 backend with its host side (sdl2.c, pads.c, the only objects that
 * call SDL) compiled with -finstrument-functions: every function entry
 * there must be on this, the host's, thread, but for the audio callback on
 * SDL's own (qbrt_sdl2_play_queues, docs/adr/1622-*.md), and with --expect-window the
 * host thread must have shown a frame (qbrt_sdl2_op_show) and read the
 * window's events (qbrt_sdl2_op_input, _pump or _pad_poll) (docs/adr/1222-*.md). */
#define _XOPEN_SOURCE 700
#include "qbrt.h"
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#define pipe(fd) _pipe((fd), 4096, _O_BINARY)
#endif

#define MAX_FEEDS 8

static int failed;
static int pipe_w = -1;
static long close_at = -1;
static int n_feeds;
static struct {
    long at;
    char text[2048];
} feeds[MAX_FEEDS];

static void fail(const char *what) {
    printf("FAIL %s\n", what);
    failed = 1;
}

#ifdef QBRT_HOST_TEST_SDL2
#include "../../backends/sdl2/layer.h"

#include <pthread.h>

static pthread_t host_thread;
static long host_shows, host_pumps, off_host;
static __thread int audio_thread; /* SDL's own, which runs the backend's callback and nothing else of it */

/* Called at each function entry of the backend's host side. The program
 * thread and the host thread alternate strictly, so the counts need no lock. */
void __cyg_profile_func_enter(void *fn, void *site) {
    (void)site;
    if (!pthread_equal(pthread_self(), host_thread)) {
        if (fn == (void *)qbrt_sdl2_play_queues)
            audio_thread = 1;
        if (audio_thread)
            return;
        if (!off_host++)
            fprintf(stderr, "host_driver: sdl2 host side entered on the program thread at %p\n", fn);
        return;
    }
    if (fn == (void *)qbrt_sdl2_op_show)
        host_shows++;
    else if (fn == (void *)qbrt_sdl2_op_input || fn == (void *)qbrt_sdl2_op_pump || fn == (void *)qbrt_sdl2_op_pad_poll)
        host_pumps++;
}

void __cyg_profile_func_exit(void *fn, void *site) {
    (void)fn;
    (void)site;
}

static void check_threads(int expect_window) {
    fprintf(stderr, "host_driver: sdl2 host side: %ld frames shown and %ld event reads on the host thread, %ld entries on the program thread\n",
            host_shows, host_pumps, off_host);
    if (off_host)
        fail("the sdl2 backend's host side runs only on the host thread");
    if (expect_window && !host_shows)
        fail("the host thread shows the frames");
    if (expect_window && !host_pumps)
        fail("the host thread reads the window's events");
}
#endif

/* Writes what is due once `waits` input waits have been reported. */
static void feed_pipe(long waits) {
    for (int i = 0; i < n_feeds; i++)
        if (feeds[i].at == waits && pipe_w >= 0) {
            size_t len = strlen(feeds[i].text);
            if (write(pipe_w, feeds[i].text, len) != (ssize_t)len)
                fail("write to the stdin pipe");
        }
    if (close_at == waits && pipe_w >= 0) {
        close(pipe_w);
        pipe_w = -1;
    }
}

static void unescape(char *dst, size_t cap, const char *src) {
    size_t n = 0;
    for (; *src && n + 1 < cap; src++) {
        if (src[0] == '\\' && src[1] == 'n') {
            dst[n++] = '\n';
            src++;
        } else {
            dst[n++] = *src;
        }
    }
    dst[n] = 0;
}

int main(int argc, char **argv) {
    long stop_after = -1, steps = 0, waits = 0;
    qbrt_host_step_info st;
    int code = 0, use_pipe = 0, expect_window = 0;
#ifdef QBRT_HOST_TEST_SDL2
    host_thread = pthread_self();
#endif
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--budget") && i + 1 < argc) {
            qbrt_host_set_poll_budget(strtoull(argv[++i], NULL, 10));
        } else if (!strcmp(argv[i], "--stop-after") && i + 1 < argc) {
            stop_after = strtol(argv[++i], NULL, 10);
        } else if (!strcmp(argv[i], "--expect-window")) {
            expect_window = 1;
        } else if (!strcmp(argv[i], "--pipe")) {
            use_pipe = 1;
        } else if (!strcmp(argv[i], "--feed") && i + 2 < argc && n_feeds < MAX_FEEDS) {
            feeds[n_feeds].at = strtol(argv[++i], NULL, 10);
            unescape(feeds[n_feeds].text, sizeof feeds[n_feeds].text, argv[++i]);
            n_feeds++;
        } else if (!strcmp(argv[i], "--close") && i + 1 < argc) {
            close_at = strtol(argv[++i], NULL, 10);
        } else {
            fprintf(stderr, "usage: host_driver [--budget NS] [--stop-after N] [--pipe [--feed N TEXT]... [--close N]] "
                            "[--expect-window]\n");
            return 2;
        }
    }
    (void)expect_window;
    if (use_pipe) {
        int fd[2];
        if (pipe(fd) != 0 || dup2(fd[0], 0) < 0) {
            fail("stdin pipe");
            return 99;
        }
        close(fd[0]);
        pipe_w = fd[1];
        feed_pipe(0);
    }
    if (qbrt_host_start(argc, argv) != 0) {
        fail("qbrt_host_start");
        return 99;
    }
    if (qbrt_host_start(argc, argv) != -1)
        fail("a second qbrt_host_start is refused");
    for (;;) {
        if (stop_after >= 0 && steps == stop_after) {
            code = qbrt_host_stop();
            printf("stopped %d\n", code);
            qbrt_host_step(&st);
            if (st.kind != QBRT_STEP_FINISHED || st.exit_code != code)
                fail("a step after qbrt_host_stop reports the end");
            break;
        }
        qbrt_host_step(&st);
        steps++;
        if (st.kind == QBRT_STEP_FINISHED) {
            printf("finished %d\n", st.exit_code);
            code = st.exit_code;
            qbrt_host_step(&st);
            if (st.kind != QBRT_STEP_FINISHED || st.exit_code != code)
                fail("a step after the end reports the end again");
            if (qbrt_host_stop() != code)
                fail("qbrt_host_stop returns the exit status");
            break;
        }
        switch (st.kind) {
        case QBRT_STEP_FRAME:
            printf("step frame\n");
            break;
        case QBRT_STEP_WAIT:
            if (st.wait_ns == QBRT_WAIT_INPUT) {
                printf("step wait input\n");
                feed_pipe(++waits);
            } else
                printf("step wait %llu\n", (unsigned long long)st.wait_ns);
            break;
        case QBRT_STEP_POLL:
            printf("step poll\n");
            break;
        default:
            fail("unknown step kind");
            return 99;
        }
    }
#ifdef QBRT_HOST_TEST_SDL2
    check_threads(expect_window);
#endif
    fflush(stdout);
    return failed ? 99 : code;
}
