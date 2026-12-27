/* The process entry of a native Nintendo Switch homebrew app (make
 * TARGET=switch BACKEND=sdl2, docs/adr/1383-*.md), in place of
 * core/qbrt_entry.c, and the libnx queries of switch_host.h.
 *
 * An app launched from the homebrew menu has no launch folder a person
 * chose. The start directory (_STARTDIR$, where a program writes its own
 * files) is the app's directory on the SD card, sdmc:/switch/NAME, made when
 * it is missing, so settings and saves stay there across launches. The
 * program's directory (the current directory, as the executable's is on the
 * desktop) is the app's RomFS, the data files packed into the .nro, when it
 * has one; else the start directory. argv[0] names the app in that
 * directory; the arguments scripts/switch-app.sh baked in come next, then
 * any the launcher passed (nxlink). The arguments, the execution mode
 * (host-driven, docs/adr/1062-*.md) and the program's start are
 * native_main.c's, shared with the PS Vita's app.
 *
 * The system suspends the app while the HOME menu is open or the console
 * sleeps; libnx's applet hook reports each change of focus, which the
 * backend gives the program as focus events (sdl2.c).
 *
 * NAME and the baked arguments come from the object
 * scripts/native-app-lib.sh writes for each app (qbrt_app_name,
 * qbrt_app_args). */
#include <switch.h>

#include "../../platform.h"
#include "native_main.h"
#include "switch_host.h"

#include <stdio.h>
#include <string.h>

static AppletHookCookie hook_cookie;
/* focus changes not yet read, oldest first: leaving for the HOME menu and
 * coming back can both arrive in one pump after a suspension */
static int focus_q[8], focus_n;

static void applet_hook(AppletHookType type, void *param) {
    int in;
    (void)param;
    if (type != AppletHookType_OnFocusState)
        return;
    in = appletGetFocusState() == AppletFocusState_InFocus;
    if (focus_n > 0 && focus_q[focus_n - 1] == in)
        return;
    if (focus_n == (int)(sizeof focus_q / sizeof *focus_q))
        focus_n--;
    focus_q[focus_n++] = in;
}

int qbrt_switch_handheld(void) {
    return appletGetOperationMode() == AppletOperationMode_Handheld;
}

int qbrt_switch_pad_connected(int index) {
    if (index < 0 || index > 7)
        return 0;
    if (index == 0 && hidGetNpadStyleSet(HidNpadIdType_Handheld) != 0)
        return 1;
    return hidGetNpadStyleSet((HidNpadIdType)(HidNpadIdType_No1 + index)) != 0;
}

int qbrt_switch_focus_changed(int *in_focus) {
    if (focus_n == 0)
        return 0;
    *in_focus = focus_q[0];
    memmove(focus_q, focus_q + 1, (size_t)(focus_n - 1) * sizeof *focus_q);
    focus_n--;
    return 1;
}

int main(int argc, char **argv) {
    static char start[512], self[600];
    snprintf(start, sizeof start, "sdmc:/switch/%s", qbrt_app_name);
    qbrt_plat_mkdir("sdmc:/switch");
    qbrt_plat_mkdir(start);
    if (R_SUCCEEDED(romfsInit()))
        snprintf(self, sizeof self, "romfs:/%s.nro", qbrt_app_name);
    else
        snprintf(self, sizeof self, "%s/%s.nro", start, qbrt_app_name);
    /* suspended at the HOME menu and in sleep, as libnx's default, but told
     * so (an applet, launched from the Album, cannot set it and keeps its mode) */
    appletSetFocusHandlingMode(AppletFocusHandlingMode_SuspendHomeSleepNotify);
    appletHook(&hook_cookie, applet_hook, NULL);
    return qbrt_native_run(start, self, argc, argv);
}
