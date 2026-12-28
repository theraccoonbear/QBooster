/* Prints the AppleScript of the sdl2 backend's dialogs, for scripts/dialog-osascript-test.sh. */
#include <stdio.h>

static const char script[] =
#include "dialogs_osascript.h"
    ;

int main(void) {
    fputs(script, stdout);
    return 0;
}
