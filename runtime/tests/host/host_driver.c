/* A host for the handshake tests of host-driven execution (platform.h
 * section 9, docs/adr/1062-*.md), run by scripts/host-test.sh. It is linked
 * with a program qbooster translated from runtime/tests/host/NAME.bas and
 * replaces the runtime's main(): it steps the program and writes one line
 * per step to stdout, the stream the program's PRINT writes to, so the
 * output shows the order in which program and host ran.
 *
 * usage: host_driver [--budget NS] [--stop-after N]
 *   --budget NS     the poll budget (default: the runtime's, one host frame)
 *   --stop-after N  call qbrt_host_stop() after N steps that did not finish
 *
 * Checks of its own, reported as "FAIL ..." lines and exit status 99: each
 * step reports a known kind, a wait's wait_ns, a step after the end reports
 * the end again, and qbrt_host_stop() returns the status the end reported. */
#include "qbrt.h"
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failed;

static void fail(const char *what) {
    printf("FAIL %s\n", what);
    failed = 1;
}

int main(int argc, char **argv) {
    long stop_after = -1, steps = 0;
    qbrt_host_step_info st;
    int code = 0;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--budget") && i + 1 < argc) {
            qbrt_host_set_poll_budget(strtoull(argv[++i], NULL, 10));
        } else if (!strcmp(argv[i], "--stop-after") && i + 1 < argc) {
            stop_after = strtol(argv[++i], NULL, 10);
        } else {
            fprintf(stderr, "usage: host_driver [--budget NS] [--stop-after N]\n");
            return 2;
        }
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
            if (st.wait_ns == QBRT_WAIT_INPUT)
                printf("step wait input\n");
            else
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
    fflush(stdout);
    return failed ? 99 : code;
}
