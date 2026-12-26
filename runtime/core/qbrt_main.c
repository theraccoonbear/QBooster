/* END and SYSTEM (the process entry: qbrt_entry.c). */
#include "qbrt.h"
#include "../platform.h"

static void finish(int code) {
    qbrt_snd_finish();
    qbrt_tmp_cleanup();
    qbrt_plat_shutdown();
    /* the status of qb64pe on Linux is the low 8 bits on every target: a Windows
     * process keeps all 32 bits, and exit(-1) there is not 255 (CI, windows cases) */
    qbrt_exit(code & 255);
}

/* The wait of sub_end (libqb.cpp) in a shown window: buffered keys are
 * dropped, then the program waits for INKEY$ to give a key, polling as the
 * window's other waits do. A close request ends it (libqb: stop_program).
 * Where no key can ever arrive (the headless backend with no input script, or
 * one whose steps are used up) qb64pe would wait forever; the program stops
 * with a message and status 1, as a console INPUT at the end of input does
 * (docs/adr/1628-*.md). */
static void end_wait_key(int code) {
    size_t mark = qbrt_tmp_mark();
    while (qbrt_inkey()->len)
        qbrt_tmp_free_to(mark);
    for (;;) {
        int got = qbrt_inkey()->len != 0;
        qbrt_tmp_free_to(mark);
        if (got || qbrt_plat_exit_requests())
            break;
        if (!qbrt_plat_key_can_arrive()) {
            static const char msg[] = "qbrt: END in a program without $CONSOLE: no key can arrive to end its wait\n";
            qbrt_snd_finish();
            qbrt_plat_shutdown();
            qbrt_plat_error_write(msg, sizeof msg - 1);
            qbrt_exit(1);
        }
        qbrt_wait_ns(9000000u);
    }
    finish(code);
}

/* END. qb64pe's sub_end closes every file, then: in a program with a shown
 * window, prints "Press any key to continue" on its display page and waits
 * for a key (a $CONSOLE program too); with the screen hidden or in a
 * $CONSOLE:ONLY program, a program with a console writes a newline and
 * "Press enter to continue" and reads a line of input
 * (conformance/end_prompt.bas), one without just ends. */
void qbrt_end(int code) {
    static const char msg[] = "\nPress enter to continue";
    char line[256];
    qbrt_close(0, 0);
    if (qbrt_gfx_end_prompt()) {
        end_wait_key(code);
        return;
    }
    if (qbrt_gfx_has_console()) {
        qbrt_plat_console_write(msg, sizeof msg - 1);
        qbrt_wait_input();
        qbrt_plat_console_read_line(line, sizeof line);
    }
    finish(code);
}

void qbrt_system(int code) {
    finish(code);
}
