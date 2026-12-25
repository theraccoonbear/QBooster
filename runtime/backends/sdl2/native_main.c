/* The part of the process entry that the native console apps share
 * (native_main.h): the start directory, the program's arguments and the
 * execution mode. switch_main.c and vita_main.c do the platform's own
 * set-up and then call qbrt_native_run.
 *
 * An app launched from a console's menu has no launch folder a person chose.
 * The start directory (_STARTDIR$, where a program writes its own files) is
 * the app's folder on the writable storage, so settings and saves stay there
 * across launches; the program's directory (the current directory once
 * qbrt_enter_exe_dir has run, as the executable's is on the desktop) is where
 * argv[0] names the app: the app's read-only data (a Switch .nro's RomFS, a
 * Vita .vpk's app0:/), or the start directory when there is none.
 *
 * An app runs host-driven (docs/adr/1062-*.md), as an iOS app does: the
 * program on a thread of its own with a 64 MiB stack, the host loop and every
 * SDL call (docs/adr/1222-*.md) on the main thread. QBRT_EXEC=straight runs
 * the program straight through on the main thread. */
#include "../../core/qbrt.h"
#include "../../platform.h"
#include "native_main.h"

#include <string.h>

#define MAX_ARGS 64

int qbrt_native_run(const char *start, const char *self, int argc, char **argv) {
    static char *args[MAX_ARGS + 1];
    const char *mode;
    int n = 0, i;
    qbrt_plat_chdir(start);
    args[n++] = (char *)self;
    for (i = 0; qbrt_app_args[i] && n < MAX_ARGS; i++)
        args[n++] = (char *)qbrt_app_args[i];
    for (i = 1; i < argc && n < MAX_ARGS; i++)
        args[n++] = argv[i];
    args[n] = NULL;

    mode = qbrt_plat_getenv("QBRT_EXEC");
    if (!mode || !*mode || !strcmp(mode, "host"))
        return qbrt_host_main(n, args);
    if (strcmp(mode, "straight")) {
        static const char msg[] = "qbrt: QBRT_EXEC must be straight or host\n";
        qbrt_plat_error_write(msg, sizeof msg - 1);
        return 2;
    }
    qbrt_plat_init(n, args);
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(0); /* falling off the end of the program is an implicit END */
    return 0;
}
