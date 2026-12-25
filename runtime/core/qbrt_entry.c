/* Process entry, in an object of its own so that a host with an entry of
 * its own (a test driver, later libretro or the browser) links without it
 * and drives the program through platform.h section 9.
 *
 * QBRT_EXEC selects the execution mode (docs/adr/1062-*.md): unset, empty
 * or "straight" runs the program straight through on this thread; "host"
 * runs it host-driven on a program thread of its own. */
#include "qbrt.h"
#include "../platform.h"

#include <string.h>

int main(int argc, char **argv) {
    const char *mode = qbrt_plat_getenv("QBRT_EXEC");
    if (mode && !strcmp(mode, "host"))
        return qbrt_host_main(argc, argv);
    if (mode && *mode && strcmp(mode, "straight")) {
        static const char msg[] = "qbrt: QBRT_EXEC must be straight or host\n";
        qbrt_plat_error_write(msg, sizeof msg - 1);
        return 2;
    }
    qbrt_plat_init(argc, argv);
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(0); /* falling off the end of the program is an implicit END */
    return 0;
}
