/* The process entry of a native PS Vita app (make TARGET=vita BACKEND=sdl2,
 * docs/adr/1442-*.md), in place of core/qbrt_entry.c.
 *
 * app0: is the installed application's read-only folder, the .vpk's files;
 * the program's directory (the current directory, as the executable's is on
 * the desktop) is its root, where a program's data files are, and argv[0]
 * names the app there. The start directory (_STARTDIR$, where a program
 * writes its own files) is ux0:data/NAME on the memory card, made when it is
 * missing, so settings and saves stay there across launches. The arguments
 * scripts/vita-app.sh baked in come next. The arguments, the execution mode
 * (host-driven, docs/adr/1062-*.md) and the program's start are
 * native_main.c's, shared with the Switch's app (docs/adr/1383-*.md).
 *
 * NAME and the baked arguments come from the object
 * scripts/native-app-lib.sh writes for each app (qbrt_app_name,
 * qbrt_app_args). */
#include "../../platform.h"
#include "native_main.h"

#include <stdio.h>

int main(int argc, char **argv) {
    static char start[512], self[600];
    snprintf(start, sizeof start, "ux0:data/%s", qbrt_app_name);
    snprintf(self, sizeof self, "app0:/%s", qbrt_app_name);
    qbrt_plat_mkdir("ux0:data");
    qbrt_plat_mkdir(start);
    return qbrt_native_run(start, self, argc, argv);
}
