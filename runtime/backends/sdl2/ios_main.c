/* The process entry of an iOS app (make TARGET=ios, docs/adr/1073-*.md), in
 * place of core/qbrt_entry.c: SDL2's UIKit main (libSDL2main) starts the
 * application and calls SDL_main on the main thread once it has launched.
 *
 * An app has no launch folder. The start directory (_STARTDIR$, the folder a
 * program's relative paths for its own files resolve against) is the app's
 * Documents folder, the one directory of its data container a person can
 * reach (Files app, Finder) and that is kept across launches and backed up;
 * the current directory then becomes the bundle, the executable's directory,
 * as on the desktop (qbrt_enter_exe_dir).
 *
 * An app runs host-driven (docs/adr/1062-*.md): the program on a thread of
 * its own with a 64 MiB stack, the host loop and every SDL call (ADR-1222)
 * on this thread, the main thread UIKit requires. QBRT_EXEC=straight runs it
 * straight through on the main thread instead. An app gets no environment
 * from a person; a test passes it through simctl (SIMCTL_CHILD_QBRT_EXEC).
 *
 * SDL2's UIKit delegate does not exit when SDL_main returns (its
 * postFinishLaunch leaves exit commented out, so an app may go on in the
 * Cocoa event loop), so SDL_main exits itself, as main() returning does. */
#include "../../core/qbrt.h"
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int SDL_main(int argc, char *argv[]);

int SDL_main(int argc, char *argv[]) {
    const char *home = qbrt_plat_getenv("HOME");
    char docs[4096];
    if (home && *home && snprintf(docs, sizeof docs, "%s/Documents", home) < (int)sizeof docs) {
        qbrt_plat_mkdir(docs);
        qbrt_plat_chdir(docs);
    }
    const char *mode = qbrt_plat_getenv("QBRT_EXEC");
    if (!mode || !*mode || !strcmp(mode, "host"))
        exit(qbrt_host_main(argc, argv));
    if (strcmp(mode, "straight")) {
        static const char msg[] = "qbrt: QBRT_EXEC must be straight or host\n";
        qbrt_plat_error_write(msg, sizeof msg - 1);
        exit(2);
    }
    qbrt_plat_init(argc, argv);
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(0); /* falling off the end of the program is an implicit END */
    exit(0);
}
