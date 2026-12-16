/* Process entry, END and SYSTEM. */
#include "qbrt.h"
#include "../platform.h"

#include <stdlib.h>

static void finish(int code) {
    qbrt_snd_finish();
    qbrt_tmp_cleanup();
    qbrt_plat_shutdown();
    exit(code);
}

/* END in a $CONSOLE:ONLY program: qb64pe 4.5.0 writes a newline and
 * "Press enter to continue", then waits for a line of input
 * (conformance/end_prompt.bas). */
void qbrt_end(void) {
    static const char msg[] = "\nPress enter to continue";
    char line[256];
    /* without a console, qb64pe's END waits for a key in the window */
    if (!qbrt_gfx_has_console())
        qbrt_unimplemented("END in a program without $CONSOLE (it waits for a key in the window)");
    qbrt_plat_console_write(msg, sizeof msg - 1);
    qbrt_plat_console_read_line(line, sizeof line);
    finish(0);
}

void qbrt_system(int code) {
    finish(code);
}

int main(int argc, char **argv) {
    qbrt_plat_init(argc, argv);
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(); /* falling off the end of the program is an implicit END */
    return 0;
}
