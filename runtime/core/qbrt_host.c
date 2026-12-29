/* Host-driven execution (docs/adr/1062-*.md): qbrt_yield, the host entry
 * of platform.h section 9, the end of the program in either mode, the
 * desktop host loop and the back-edge watchdog.
 *
 * Straight-through mode (the default): qbrt_yield returns at once and the
 * program ends with exit(). Host-driven mode (QBRT_EXEC=host on the
 * desktop, or a host that calls qbrt_host_start): the program runs on the
 * context the mechanism gives it (a thread on the desktop), yields to the
 * host at the yield points, and ends by reporting "finished". Every
 * platform call, and the program's waits, stay on the program's context,
 * so the program does the same platform calls in the same order in both
 * modes; a backend runs the work that belongs on the host's thread through
 * qbrt_host_call (docs/adr/1222-*.md). */
#include "qbrt.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

/* The program's stack, reserved, not committed: TYPE locals of hundreds of
 * KB live on it (ADR-0017). Set explicitly, since secondary threads get
 * small default stacks on some platforms. */
#define PROGRAM_STACK_BYTES ((size_t)64 << 20)
#define DEFAULT_POLL_BUDGET_NS 16666667u /* one host frame at 60 Hz */
#define WATCHDOG_PERIOD 1024

int32_t qbrt_wd_left = WATCHDOG_PERIOD;

static int host_mode;     /* 1 once qbrt_host_start has run */
static int desktop_host;  /* 1 when qbrt_host_main steps the program */
static int started, finished, stop_requested;
static int exit_status;
static int yield_kind;
static uint64_t yield_wait_ns;
static uint64_t poll_budget = DEFAULT_POLL_BUDGET_NS;
static uint64_t last_yield_ns;
static int prog_argc;
static char **prog_argv;

void qbrt_exit(int code) {
    if (!host_mode)
        exit(code);
    exit_status = code;
    qbrt_plat_ctx_exit();
    abort();
}

static void program_entry(void) {
    if (stop_requested)
        return;
    qbrt_plat_init(prog_argc, prog_argv);
    last_yield_ns = qbrt_plat_time_ns();
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(0); /* the implicit END, as in main() */
}

void qbrt_yield(int kind) {
    if (!host_mode)
        return;
    if (kind == QBRT_YIELD_POLL && qbrt_plat_time_ns() - last_yield_ns < poll_budget)
        return;
    yield_kind = kind;
    qbrt_plat_ctx_yield();
    if (stop_requested)
        qbrt_system(0);
    last_yield_ns = qbrt_plat_time_ns();
}

void qbrt_wait_ns(uint64_t ns) {
    qbrt_snd_poll(); /* what SOUND and PLAY queued is heard while the program waits */
    if (host_mode) {
        yield_wait_ns = ns;
        qbrt_yield(QBRT_YIELD_WAIT);
    }
    qbrt_plat_sleep_ns(ns);
    /* the wait is part of the yield: the poll budget counts from its end */
    if (host_mode)
        last_yield_ns = qbrt_plat_time_ns();
}

/* Yields until a line of console input can be read without blocking
 * (docs/adr/1223-*.md). Under the desktop host each check may wait one poll
 * budget for input, so a program waiting at a terminal does not spin; any
 * other host gets a check that never blocks. */
void qbrt_wait_input(void) {
    qbrt_snd_poll(); /* what SOUND and PLAY queued is heard while the program waits */
    if (!host_mode)
        return;
    do {
        yield_wait_ns = QBRT_WAIT_INPUT;
        qbrt_yield(QBRT_YIELD_WAIT);
    } while (!qbrt_plat_console_line_ready(desktop_host ? poll_budget : 0));
    last_yield_ns = qbrt_plat_time_ns();
}

void qbrt_host_call(void (*fn)(void *), void *arg) {
    if (host_mode)
        qbrt_plat_ctx_call(fn, arg);
    else
        fn(arg);
}

void qbrt_watchdog(void) {
    qbrt_wd_left = WATCHDOG_PERIOD;
    qbrt_yield(QBRT_YIELD_POLL);
}

int qbrt_host_start(int argc, char **argv) {
    int r;
    if (started)
        return -1;
    prog_argc = argc;
    prog_argv = argv;
    r = qbrt_plat_ctx_start(program_entry, PROGRAM_STACK_BYTES);
    if (r != 0)
        return r;
    started = 1;
    host_mode = 1;
    return 0;
}

void qbrt_host_set_poll_budget(uint64_t ns) {
    poll_budget = ns;
}

static void run_once(void) {
    yield_kind = 0;
    yield_wait_ns = 0;
    if (qbrt_plat_ctx_resume()) {
        finished = 1;
        qbrt_plat_ctx_join();
    }
}

void qbrt_host_step(qbrt_host_step_info *info) {
    if (started && !finished)
        run_once();
    memset(info, 0, sizeof *info);
    if (!started || finished) {
        info->kind = QBRT_STEP_FINISHED;
        info->exit_code = exit_status;
        return;
    }
    info->kind = yield_kind == QBRT_YIELD_FRAME ? QBRT_STEP_FRAME
               : yield_kind == QBRT_YIELD_WAIT  ? QBRT_STEP_WAIT
                                                : QBRT_STEP_POLL;
    info->wait_ns = yield_wait_ns;
}

int qbrt_host_stop(void) {
    if (started && !finished) {
        stop_requested = 1;
        run_once();
    }
    return exit_status;
}

static void host_fail(const char *msg) {
    qbrt_plat_error_write(msg, strlen(msg));
}

/* The desktop host: steps the program until it finishes. Waits happen on
 * the program's side (platform.h section 9), so every step follows the
 * last at once; an input wait checks for a line for up to one poll budget
 * before it yields again (qbrt_wait_input). QBRT_POLL_BUDGET_NS sets the
 * poll budget (0: yield at every poll point, the stress setting of
 * ADR-1062). */
int qbrt_host_main(int argc, char **argv) {
    qbrt_host_step_info st;
    int r;
    const char *b = qbrt_plat_getenv("QBRT_POLL_BUDGET_NS");
    if (b && *b) {
        uint64_t v = 0;
        const char *p;
        for (p = b; *p >= '0' && *p <= '9' && v <= UINT64_MAX / 10 - 1; p++)
            v = v * 10 + (uint64_t)(*p - '0');
        if (*p) {
            host_fail("qbrt: QBRT_POLL_BUDGET_NS must be a number of nanoseconds\n");
            return 2;
        }
        qbrt_host_set_poll_budget(v);
    }
    desktop_host = 1;
    r = qbrt_host_start(argc, argv);
    if (r != 0) {
        char msg[80] = "qbrt: cannot start the program thread (error ";
        size_t n = strlen(msg);
        unsigned v = r < -1 ? (unsigned)-r : 0;
        char digits[12];
        int d = 0;
        do
            digits[d++] = (char)('0' + v % 10);
        while ((v /= 10) != 0);
        while (d)
            msg[n++] = digits[--d];
        msg[n++] = ')';
        msg[n++] = '\n';
        msg[n] = 0;
        host_fail(msg);
        return 1;
    }
    do
        qbrt_host_step(&st);
    while (st.kind != QBRT_STEP_FINISHED);
    return qbrt_host_stop();
}
