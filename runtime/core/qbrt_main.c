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

/* END in a $CONSOLE:ONLY program: qb64pe 4.5.0 writes a newline and
 * "Press enter to continue", then waits for a line of input
 * (conformance/end_prompt.bas). */
void qbrt_end(int code) {
    static const char msg[] = "\nPress enter to continue";
    char line[256];
    /* without a console, qb64pe's END waits for a key in the window */
    if (!qbrt_gfx_has_console())
        qbrt_unimplemented("END in a program without $CONSOLE (it waits for a key in the window)");
    qbrt_plat_console_write(msg, sizeof msg - 1);
    qbrt_wait_input();
    qbrt_plat_console_read_line(line, sizeof line);
    finish(code);
}

void qbrt_system(int code) {
    finish(code);
}
